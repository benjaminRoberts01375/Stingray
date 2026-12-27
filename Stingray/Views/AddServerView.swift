//
//  AddServerView.swift
//  Stingray
//
//  Created by Ben Roberts on 11/12/25.
//

import CoreImage.CIFilterBuiltins
import SwiftUI

/// Two-step sign-in: connect to a server, then authenticate by password or Quick Connect.
/// Also used to refresh an existing user's credentials, in which case the new tokens land on the existing user rather than
/// creating a second one. While connected, Quick Connect is polled every five seconds until the user enters the code or the
/// view disappears.
public struct AddServerView: View {
    @Environment(SettingsModel.self) public var settings: SettingsModel
    @Environment(\.dismiss) public var dismiss

    /// Transport the user picked. Also selects which address fields are shown
    @State private var httpProcol: HttpProtocol = .http
    /// Hostname for HTTP, or the full URL for HTTPS
    @State private var httpHostname: String = ""
    /// Port, only used for HTTP. Defaults to Jellyfin's
    @State private var httpPort: String = "8096"

    /// Entered username
    @State private var username: String = ""
    /// Entered password
    @State private var password: String = ""

    /// Code the user types into Jellyfin. `nil` when Quick Connect is unavailable
    @State private var quickConnectCode: String?
    /// Underlying failure, shown expandable beneath the form
    @State private var error: RError?
    /// Human-readable summary of `error`
    @State private var errorSummary: LocalizedStringKey = ""
    /// Whether a request is in flight, which disables the form
    @State private var loading: Bool = false
    /// Whether the server has been reached. Also gates the Quick Connect polling loop
    @State private var connected: Bool = false
    /// Validated base URL of the server
    @State private var jellyfinURL: URL?

    /// Login state, set once authentication succeeds
    @Binding public var loggedIn: LoginState

    /// Location where all users are stored
    public var userModel: UserModelProtocol

    /// Creates the sign-in form
    /// - Parameters:
    ///   - loginState: Login state to update once authentication succeeds
    ///   - userModel: Location where the resulting user is stored
    public init(loginState: Binding<LoginState>, userModel: UserModelProtocol) {
        self._loggedIn = loginState
        self.userModel = userModel
    }

    /// Generate a QR Code from a URL
    /// - Parameter url: URL to encode
    /// - Returns: QR Code if available
    public static func generateQRCode(from url: URL) -> UIImage? {
        let filter = CIFilter.qrCodeGenerator()
        filter.message = Data(url.absoluteString.utf8)

        guard let outputImage = filter.outputImage,
              let cgImage = CIContext().createCGImage(outputImage, from: outputImage.extent)
        else { return nil }
        return UIImage(cgImage: cgImage)
    }

    /// Autofills connection info, prefers the current user's login info
    public func loadExistingServerInfo() {
        guard let serviceURL = self.userModel.activeUser?.serviceURL ?? self.userModel.getUsers().first?.serviceURL
        else { return }
        if serviceURL.scheme == "https" { httpProcol = .https }

        httpPort = String(serviceURL.port ?? 8096)
        httpHostname = serviceURL.host ?? ""
    }

    /// Turns the current `error` into a user-facing summary and clears the loading state.
    /// Network failures are rewritten into protocol-specific advice, since "check your hostname and port" only makes sense over
    /// HTTP.
    private func setError() {
        guard let error = self.error else { return }
        if let netErr = error.last() as? NetworkError {
            self.errorSummary = NetworkError.overrideNetErrorMessage(netErr: netErr, httpProtocol: self.httpProcol)
            Log.error("Error signing in: \(error.rDescription())")
        }
        else {
            self.errorSummary = "An unexpected error occurred. Please make sure your login details are correct."
            Log.error("Unknown error while signing in: \(error)")
        }
        self.loading = false
    }

    /// Initial connection to server before Username and Password or Quick Connect can be used
    private func connectToServer() {
        self.error = nil
        self.quickConnectCode = nil
        self.loading = true

        // Setup URL
        var url: URL?
        switch httpProcol {
        case .http:
            url = URL(string: "http://\(httpHostname):\(httpPort)")
        case .https:
            url = URL(string: "https://\(httpHostname)")
        }
        guard let url else {
            let netError: NetworkError
            switch httpProcol {
            case .http:
                netError = NetworkError.invalidURL("http://\(httpHostname):\(httpPort)")
                self.error = netError
                self.errorSummary = NetworkError.overrideNetErrorMessage(netErr: netError, httpProtocol: .http)
            case .https:
                netError = NetworkError.invalidURL("https://\(httpHostname)")
                self.error = netError
                self.errorSummary = NetworkError.overrideNetErrorMessage(netErr: netError, httpProtocol: .https)
            }
            self.loading = false
            return
        }
        self.jellyfinURL = url

        // Check if quick connect is available
        Task {
            let jellyfinServerInfo = JellyfinQuickConnectModel(url: url)
            var quickConnectAvailable = false
            do {
                quickConnectAvailable = try await jellyfinServerInfo.getQuickConnectEnabled()
                self.connected = true
            } catch let error as RError {
                self.connected = false
                self.error = error
                self.setError()
                return
            } catch {
                self.connected = false
                return
            }
            self.loading = false

            if quickConnectAvailable {
                // Get the code for quick connect code
                do {
                    self.quickConnectCode = try await jellyfinServerInfo.getQuickConnectCodes()
                    // Start polling every 5 seconds to check if quick connect authentication succeeded
                    while self.connected {
                        let quickConnectSecret = try await jellyfinServerInfo.getQuickConnectSecret()
                        if quickConnectSecret != nil {
                            self.setupConnection(quickConnectSecret: quickConnectSecret)
                            break
                        }
                        // Wait for 5 seconds and then recheck if the user authenticated yet
                        try? await Task.sleep(for: .seconds(5))
                    }
                } catch let error as RError {
                    self.error = error
                    self.setError()
                    return
                }
                catch { return }
            }
        }
    }

    /// Setup user with the Jellyfin server
    /// - Parameter quickConnectSecret: Quick Connection secret generated by the Jellyfin server
    private func setupConnection(quickConnectSecret: String?) {
        // Setup streaming service
        self.loading = true
        Task {
            do {
                guard let jellyfinURL = jellyfinURL else {
                    Log.error("Could not unwrap server URL")
                    return
                }
                // Login using Quick Connect
                if let quickConnectSecret = quickConnectSecret {
                    let result = try await JellyfinModel.login(
                        url: jellyfinURL,
                        quickConnectSecret: quickConnectSecret,
                        userModel: self.userModel,
                        settingsModel: self.settings
                    )
                    self.loggedIn = .loggedIn(result.0, result.1)
                }
                // Login using normal credentials
                else {
                    let result = try await JellyfinModel.login(
                        url: jellyfinURL,
                        username: username,
                        password: password,
                        userModel: self.userModel,
                        settingsModel: self.settings
                    )
                    self.loggedIn = .loggedIn(result.0, result.1)
                }
            } catch let error as RError {
                self.error = AccountErrors.loginFailed(error)
                self.setError()
                // Do not dismiss on error, so return
                return
            } catch {
                self.error = AccountErrors.loginFailed(nil)
                self.setError()
                return
            }
            self.loading = false
            self.dismiss()
        }
    }

    public var body: some View {
        VStack {
            Text("Sign into Jellyfin")
                .font(.title)
                .fontWeight(.bold)
            Spacer(minLength: 0)
            HStack {
                Picker("Protocol", selection: $httpProcol) {
                    ForEach(HttpProtocol.allCases, id: \.self) { availableProtocol in
                        Text(availableProtocol.rawValue).tag(availableProtocol)
                    }
                }
                .pickerStyle(.menu)
                .disabled(self.connected || self.loading)
                switch httpProcol {
                case .http:
                    TextField("Hostname", text: $httpHostname)
                        .disabled(self.connected)
                        .opacity(self.connected ? 0.5 : 1)
                    TextField("Port", text: $httpPort)
                        .keyboardType(.numberPad)
                        .disabled(self.connected || self.loading)
                        .opacity(self.connected ? 0.5 : 1)
                case .https:
                    TextField("URL", text: $httpHostname)
                        .disabled(self.connected || self.loading)
                        .opacity(self.connected ? 0.5 : 1)
                }
            }
            .focusSection()
            if !self.connected {
                Spacer(minLength: 0)
                HStack {
                    Button("Connect") { self.connectToServer() }
                        .disabled(self.loading)
                        .focusSection()
                }
                .frame(maxWidth: .infinity)
                .focusSection()
            }
            else { Button("Disconnect") { self.connected = false } }
            if self.connected {
                Divider()
                HStack {
                    VStack {
                        Text("Enter Credentials").font(.title3)
                        TextField("Username", text: $username)
                        SecureField("Password", text: $password)
                        HStack {
                            LoadingView()
                                .opacity(0)
                            Button("Login") { self.setupConnection(quickConnectSecret: nil) }
                                .disabled(self.loading)
                        }
                        .buttonStyle(.borderedProminent)
                    }
                    // make the login 50% the size of the horizontal space
                    .frame(maxWidth: .infinity)
                    HStack {
                        VStack {
                            HStack { Divider() }
                            Text("or").font(.title2)
                            HStack { Divider() }
                        }
                    }
                    VStack {
                        Text("Quick Connect")
                            .font(.title3)
                        if let quickConnectCode { Text("Enter code \(quickConnectCode) to login") }
                        else { Text("Quick Connect not available") }
                        if let url = self.jellyfinURL?.buildURL(path: "web/#/quickconnect", urlParams: nil),
                           let qrCode = Self.generateQRCode(from: url) {
                            Image(uiImage: qrCode)
                                .interpolation(.none)
                                .resizable()
                                .accessibilityLabel("QR Code to \(url.absoluteString)")
                                .frame(width: 300, height: 300)
                                .shadow(radius: 10)
                                .padding(.horizontal)
                            Text(url.absoluteString)
                        }
                    }
                    // make the quick connect view 50% the size of the horizontal space
                    .frame(maxWidth: .infinity)
                }
                Spacer(minLength: 0)
            }
            LoadingView()
                .opacity(self.loading ? 1 : 0)
            if let error = self.error {
                ErrorView(error: error, summary: self.errorSummary)
                    .padding(.vertical)
            }
        }
        // Done separately so we can ue the @Environment, also helps against reloads
        .onAppear { self.loadExistingServerInfo() }
        .onDisappear { self.connected = false } // A small hacky fix to stop checking QuickConnect
    }
}
#if DEBUG
/// Add a simple init for accessing variables not usually accessible
extension AddServerView {
    /// Previews only: starts the form already connected to a server, as if `connectToServer()` had succeeded
    /// - Parameters:
    ///   - loginState: Login state to update once authentication succeeds
    ///   - userModel: Location where the resulting user is stored
    ///   - connectedTo: Server the form pretends to be connected to
    ///   - quickConnectCode: Quick Connect code to display
    fileprivate init(
        loginState: Binding<LoginState>,
        userModel: UserModelProtocol,
        connectedTo url: URL,
        quickConnectCode: String?
    ) {
        self.init(loginState: loginState, userModel: userModel)
        self._connected = State(initialValue: true)
        self._jellyfinURL = State(initialValue: url)
        self._quickConnectCode = State(initialValue: quickConnectCode)
    }
}

#Preview("Sign In") {
    AddServerView(loginState: .constant(.pickingUser), userModel: PreviewUserModel(users: []))
        .stingrayBackground()
        .ignoresSafeArea()
        .previewEnvironment()
}

#Preview("Connected") {
    AddServerView(
        loginState: .constant(.pickingUser),
        userModel: PreviewUserModel(users: []),
        connectedTo: URL(string: "http://420.69.69.420:8096")!,
        quickConnectCode: "123456"
    )
    .stingrayBackground()
    .ignoresSafeArea()
    .previewEnvironment()
}
#endif
