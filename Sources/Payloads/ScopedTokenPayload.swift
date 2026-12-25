import Foundation
import JWT
import Vapor
import FlorShopDTOs

public struct ScopedTokenPayload: JWTPayload {
    public let sub: SubjectClaim
    public let aud: AudienceClaim
    public let companyCic: String
    public let subsidiaryCic: String
    public let isOwner: Bool
    public let type: String
    public let iss: IssuerClaim
    public let iat: IssuedAtClaim
    public let exp: ExpirationClaim

    public init(
        subject: String,
        aud: String,
        companyCic: String,
        subsidiaryCic: String,
        isOwner: Bool = false,
        iss: String,
        issuedAt: Date,
        expiration: Date
    ) {
        self.sub = .init(value: subject)
        self.aud = .init(value: [aud])
        self.companyCic = companyCic
        self.subsidiaryCic = subsidiaryCic
        self.isOwner = isOwner
        self.type = "scoped"
        self.iss = .init(value: iss)
        self.iat = .init(value: issuedAt)
        self.exp = .init(value: expiration)
    }

    public func verify(using signer: some JWTAlgorithm) throws {
        try exp.verifyNotExpired()
    }
}

public struct BaseTokenMiddleware: AsyncMiddleware {
    public init() {}

    @Sendable
    public func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let payload = try await request.jwt.florshop.verifyBaseToken()
        request.baseTokenPayload = payload
        return try await next.respond(to: request)
    }
}

public struct ScopedTokenMiddleware: AsyncMiddleware {
    public init() {}

    @Sendable
    public func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        let payload = try await request.jwt.florshop.verifyScopedToken()
        request.scopedTokenPayload = payload
        return try await next.respond(to: request)
    }
}

public struct AuthorizationContextMiddleware: AsyncMiddleware {
    private let resolver: @Sendable (Request, ScopedTokenPayload) async throws -> AuthorizationResponse

    public init(
        resolver: @escaping @Sendable (Request, ScopedTokenPayload) async throws -> AuthorizationResponse
    ) {
        self.resolver = resolver
    }

    @Sendable
    public func respond(to request: Request, chainingTo next: any AsyncResponder) async throws -> Response {
        guard let payload = request.scopedTokenPayload else {
            throw Abort(.unauthorized, reason: "No se encontró el scoped token validado")
        }

        if request.authorizationContext == nil {
            request.authorizationContext = try await resolver(request, payload)
        }

        return try await next.respond(to: request)
    }
}

private struct BaseTokenPayloadKey: StorageKey {
    typealias Value = BaseTokenPayload
}

private struct ScopedTokenPayloadKey: StorageKey {
    typealias Value = ScopedTokenPayload
}

private struct AuthorizationContextKey: StorageKey {
    typealias Value = AuthorizationResponse
}

extension Request {
    public var baseTokenPayload: BaseTokenPayload? {
        get { storage[BaseTokenPayloadKey.self] }
        set { storage[BaseTokenPayloadKey.self] = newValue }
    }

    public var scopedTokenPayload: ScopedTokenPayload? {
        get { storage[ScopedTokenPayloadKey.self] }
        set { storage[ScopedTokenPayloadKey.self] = newValue }
    }

    public var authorizationContext: AuthorizationResponse? {
        get { storage[AuthorizationContextKey.self] }
        set { storage[AuthorizationContextKey.self] = newValue }
    }
}
