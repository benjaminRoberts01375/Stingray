//
//  URLExtension.swift
//  StingrayTests
//
//  Created by Ben Roberts on 12/15/26.
//

import Foundation
@testable import Stingray
import Testing

/// Tests for `URL.buildURL(path:urlParams:)`
@Suite("URL buildURL")
public struct URLBuildURLTests {
    /// Base URLs with and without a trailing slash build the same result
    @Test(arguments: [
        "https://example.com",
        "https://example.com/",
        "https://example.com/jellyfin",
        "https://example.com/jellyfin/",
    ])
    public func trailingSlashIndifferent(base: String) throws {
        let baseURL = try #require(URL(string: base))
        let url = try #require(baseURL.buildURL(path: "Items", urlParams: nil))
        let expected = base.hasSuffix("/") ? "\(base)Items" : "\(base)/Items"
        #expect(url.absoluteString == expected)
    }

    /// Nested relative paths are appended
    @Test
    public func nestedPath() throws {
        let baseURL = try #require(URL(string: "https://example.com/jellyfin"))
        let url = try #require(baseURL.buildURL(path: "Users/abc/Items", urlParams: nil))
        #expect(url.absoluteString == "https://example.com/jellyfin/Users/abc/Items")
    }

    /// Nil parameters don't add a query string
    @Test
    public func nilParams() throws {
        let baseURL = try #require(URL(string: "https://example.com"))
        let url = try #require(baseURL.buildURL(path: "Items", urlParams: nil))
        #expect(url.query == nil)
    }

    /// Empty parameters don't add a query string
    @Test
    public func emptyParams() throws {
        let baseURL = try #require(URL(string: "https://example.com"))
        let url = try #require(baseURL.buildURL(path: "Items", urlParams: []))
        #expect(url.query == nil)
        #expect(url.absoluteString == "https://example.com/Items")
    }

    /// Parameters are added in order
    @Test
    public func addsParams() throws {
        let baseURL = try #require(URL(string: "https://example.com/jellyfin"))
        let url = try #require(baseURL.buildURL(
            path: "Items",
            urlParams: [URLQueryItem(name: "limit", value: "10"), URLQueryItem(name: "sortBy", value: "Name")]
        ))
        #expect(url.absoluteString == "https://example.com/jellyfin/Items?limit=10&sortBy=Name")
    }

    /// Values that need escaping round-trip through the query items
    @Test
    public func escapesParamValues() throws {
        let baseURL = try #require(URL(string: "https://example.com"))
        let url = try #require(baseURL.buildURL(path: "Items", urlParams: [URLQueryItem(name: "q", value: "a b&c")]))
        let components = try #require(URLComponents(url: url, resolvingAgainstBaseURL: true))
        #expect(components.queryItems?.first?.value == "a b&c")
        #expect(url.absoluteString.contains("a%20b"))
        #expect(!url.absoluteString.contains("a b"))
    }

    /// A parameter with no value is kept as a bare name
    @Test
    public func valuelessParam() throws {
        let baseURL = try #require(URL(string: "https://example.com"))
        let url = try #require(baseURL.buildURL(path: "Items", urlParams: [URLQueryItem(name: "flag", value: nil)]))
        #expect(url.absoluteString == "https://example.com/Items?flag")
    }

    /// An empty path isn't a valid relative URL, so nothing is built
    @Test
    public func emptyPath() throws {
        let baseURL = try #require(URL(string: "https://example.com/jellyfin"))
        #expect(baseURL.buildURL(path: "", urlParams: nil) == nil)
    }

    /// Ports and schemes on the base URL are preserved
    @Test
    public func preservesPortAndScheme() throws {
        let baseURL = try #require(URL(string: "http://192.168.1.10:8096"))
        let url = try #require(baseURL.buildURL(path: "System/Info", urlParams: nil))
        #expect(url.absoluteString == "http://192.168.1.10:8096/System/Info")
    }
}
