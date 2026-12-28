//
//  LoadingStatusModel.swift
//  Stingray
//
//  Created by Ben Roberts on 12/1/26.
//

/// Outlines helpers for the various loading status types
fileprivate protocol LoadingStatusProtocol {
    /// If any amount of content has loaded yet
    var contentAvailable: Bool { get }
    /// Determines if the status has ultimately failed. Partial failures are not counted.
    var failed: Bool { get }
}

/// A loading status type that's meant for a single request being sent
public enum LoadingStatus<Value>: LoadingStatusProtocol {
    /// Not started
    case unloaded
    /// Started but no data received yet
    case loading
    /// Got data
    case complete(Value)
    /// Failed to get data
    case error(RError)

    public var contentAvailable: Bool {
        switch self {
        case .unloaded, .loading: return false
        case .complete, .error: return true
        }
    }

    public var failed: Bool {
        switch self {
        case .unloaded, .loading, .complete: return false
        case .error: return true
        }
    }
}

/// A loading status type that's meant for a multiple requests being sent
public enum LoadingPagesStatus<Value>: LoadingStatusProtocol {
    /// Not started
    case unloaded
    /// Started but no data received yet
    case loading
    /// Got some data back, but not all
    case partial([Value], [RError])
    /// Finished getting all data
    case complete([Value], [RError])

    public var contentAvailable: Bool {
        switch self {
        case .unloaded, .loading: return false
        case .complete, .partial: return true
        }
    }

    public var failed: Bool {
        switch self {
        case .unloaded, .loading, .partial: return false
        case .complete(let data, let errors): return data.isEmpty && !errors.isEmpty
        }
    }
}
