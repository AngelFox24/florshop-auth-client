import NIOConcurrencyHelpers
import Vapor
import JWT
import FlorShopDTOs

private func mapJWTError(
    _ error: JWTError,
    expired: ServerAuthErrorCode,
    invalid: ServerAuthErrorCode
) -> ServerAuthErrorCode {
    if error.errorType == .claimVerificationFailure, error.failedClaim is ExpirationClaim {
        return expired
    }
    return invalid
}

extension Request.JWT {
    public var florshop: FlorShopAuth {
        .init(_jwt: self)
    }

    public struct FlorShopAuth: Sendable {
        public let _jwt: Request.JWT

        public func verify() async throws -> InternalServiceTokenPayload {
            guard let token = _jwt._request.headers.bearerAuthorization?.token else {
                throw ServerAuthErrorCode.internalServiceTokenMissing
            }
            return try await verify(token)
        }

        public func verify(_ token: String) async throws -> InternalServiceTokenPayload {
            let keys = try await _jwt._request.application.jwt.florshop.keys(on: _jwt._request)
            do {
                let payload = try await keys.verify(token, as: InternalServiceTokenPayload.self)
                try payload.verifyClaims(_jwt._request)
                return payload
            } catch let error as JWTError {
                throw mapJWTError(
                    error,
                    expired: .internalServiceTokenExpired,
                    invalid: .internalServiceTokenInvalid
                )
            }
        }

        public func verifyBaseToken() async throws -> BaseTokenPayload {
            guard let token = _jwt._request.headers.first(name: "X-User-BaseToken") else {
                throw ServerAuthErrorCode.baseTokenMissing
            }
            return try await verifyBaseToken(token)
        }

        public func verifyBaseToken(_ token: String) async throws -> BaseTokenPayload {
            let keys = try await _jwt._request.application.jwt.florshop.keys(on: _jwt._request)
            do {
                let payload = try await keys.verify(token, as: BaseTokenPayload.self)
                try payload.verifyClaims(_jwt._request)
                return payload
            } catch let error as JWTError {
                throw mapJWTError(
                    error,
                    expired: .baseTokenExpired,
                    invalid: .baseTokenInvalid
                )
            }
        }

        public func verifyScopedToken() async throws -> ScopedTokenPayload {
            guard let token = _jwt._request.headers.first(name: "X-User-ScopedToken") else {
                throw ServerAuthErrorCode.scopedTokenMissing
            }
            return try await verifyScopedToken(token)
        }

        public func verifyScopedToken(_ token: String) async throws -> ScopedTokenPayload {
            let keys = try await _jwt._request.application.jwt.florshop.keys(on: _jwt._request)
            do {
                let payload = try await keys.verify(token, as: ScopedTokenPayload.self)
                try payload.verifyClaims(_jwt._request)
                return payload
            } catch let error as JWTError {
                throw mapJWTError(
                    error,
                    expired: .scopedTokenExpired,
                    invalid: .scopedTokenInvalid
                )
            }
        }
    }
}
extension Application.JWT {
    public var florshop: FlorShopAuth {
        .init(_jwt: self)
    }

    public struct FlorShopAuth: Sendable {
        public let _jwt: Application.JWT

        public func keys(on request: Request) async throws -> JWTKeyCollection {
            try await .init().add(jwks: jwks.get(on: request).get())
        }

        public var jwks: EndpointCache<JWKS> {
            self.storage.jwks
        }

        public var jwksEndpoint: URI {
            get { self.storage.jwksEndpoint }
            nonmutating set {
                self.storage.jwksEndpoint = newValue
                self.storage.jwks = .init(uri: newValue)
            }
        }

        private struct Key: StorageKey, LockKey {
            typealias Value = Storage
        }

        private final class Storage: Sendable {
            private struct Box: Sendable {
                var jwks: EndpointCache<JWKS>
                var jwksEndpoint: URI
            }

            private let box: NIOLockedValueBox<Box>

            var jwks: EndpointCache<JWKS> {
                get { box.withLockedValue { $0.jwks } }
                set { box.withLockedValue { $0.jwks = newValue } }
            }

            var jwksEndpoint: URI {
                get { box.withLockedValue { $0.jwksEndpoint } }
                set { box.withLockedValue { $0.jwksEndpoint = newValue } }
            }

            init() {
                let endpointString = Environment.get("FLORSHOP_AUTH_JWKS_URL") ?? "https://auth.mrangel.dev/auth"
                let endpoint = URI(string: endpointString)
                self.box = .init(.init(
                    jwks: .init(uri: endpoint),
                    jwksEndpoint: endpoint
                ))
            }
        }

        private var storage: Storage {
            if let existing = _jwt._application.storage[Key.self] {
                return existing
            }

            let lock = _jwt._application.locks.lock(for: Key.self)
            lock.lock()
            defer { lock.unlock() }

            if let existing = _jwt._application.storage[Key.self] {
                return existing
            }

            let new = Storage()
            _jwt._application.storage[Key.self] = new
            return new
        }
    }
}

extension InternalServiceTokenPayload {
    func verifyClaims(_ req: Request) throws {
        try exp.verifyNotExpired()

        guard let issEnv = Environment.get("FLORSHOP_JWT_ISSUER") else {
            throw Abort(.internalServerError, reason: "FLORSHOP_JWT_ISSUER not configured")
        }
        guard iss.value == issEnv else {
            throw ServerAuthErrorCode.internalServiceTokenInvalid
        }
        guard aud.value.contains("internal-service") else {
            throw ServerAuthErrorCode.internalServiceTokenInvalid
        }
    }
}

extension BaseTokenPayload {
    func verifyClaims(_ req: Request) throws {
        try exp.verifyNotExpired()
    }
}

extension ScopedTokenPayload {
    func verifyClaims(_ req: Request) throws {
        try exp.verifyNotExpired()
    }
}
