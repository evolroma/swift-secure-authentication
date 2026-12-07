# SwiftSecureAuthentication

A modular Swift authentication reference implementation for iOS and macOS, demonstrating secure token storage, JWT expiration inspection, asynchronous HTTPS networking, session lifecycle management, and automated software testing.

## Project Motivation

This project was inspired by real-world authentication challenges encountered while developing Evolroma, an iOS application with a cloud-hosted backend.

Troubleshooting JWT expiration and session persistence in a live application highlighted the importance of defensive programming, secure credential handling, predictable error management, and thorough testing before production deployment.

SwiftSecureAuthentication explores these principles through an independent, reusable Swift package.

## Features

- Secure access token storage using Apple Keychain
- JWT payload decoding and expiration inspection
- Session restoration and invalid session cleanup
- Asynchronous networking using Swift concurrency
- HTTPS-only request enforcement
- Rejection of URLs containing embedded credentials
- HTTP redirect protection
- Type-safe JSON decoding
- Structured authentication errors
- Network cancellation handling
- Dependency injection for isolated testing
- No external package dependencies

## Architecture

```mermaid
flowchart TD
    A[Client Application] --> B[AuthenticationService]
    B --> C[NetworkClient]
    B --> D[JSONParser]
    B --> E[SessionManager]
    E --> F[JWTInspector]
    E --> G[KeychainManager]
```

| Component | Responsibility |
|---|---|
| AuthenticationService | Coordinates login, session restoration, and logout |
| NetworkClient | Handles HTTPS requests, response validation, and redirect rejection |
| JSONParser | Provides type-safe response decoding |
| SessionManager | Manages the local authentication session lifecycle |
| JWTInspector | Inspects JWT payloads and expiration timestamps |
| KeychainManager | Stores, retrieves, updates, and removes access tokens |
| AuthenticationError | Defines structured authentication errors |
| LoginResponse | Represents the expected authentication response |

## Requirements

- Swift tools 5.10 or later
- macOS 12 or later
- iOS 15 or later
- Swift Package Manager

Platform versions represent declared deployment targets. Automated testing was performed locally on macOS.

## Installation

Clone or download this repository and add its local directory to an Xcode project using Swift Package Manager.

Import the library:

```swift
import SwiftSecureAuthentication
```

## Usage

### Login

```swift
let authentication = AuthenticationService()

let endpoint = URL(
    string: "https://api.example.com/login"
)!

let state = try await authentication.login(
    email: email,
    password: password,
    endpoint: endpoint
)
```

The authentication service sends a JSON-encoded login request, decodes the response, and delegates local session management to the session manager.

The endpoint and credentials above are illustrative. A compatible authentication backend is required.

### Restore a session

```swift
let state = try authentication.restoreSession()
```

Session restoration evaluates whether a stored token is locally restorable based on its structure and expiration.

### Logout

```swift
try authentication.logout()
```

Logout clears the locally stored session.

## Security Design

The package incorporates several defensive measures:

- Access tokens are stored using Apple Keychain rather than UserDefaults.
- Non-HTTPS requests are rejected.
- URLs containing embedded usernames or passwords are rejected.
- Automatic HTTP redirects are declined by the networking task delegate.
- Empty, malformed, and expired tokens are rejected or cleared during the relevant session operations.
- Authentication and networking failures are handled through structured errors.
- Task cancellation is checked before saving a newly authenticated session.

### Security Boundaries

JWT inspection is not cryptographic JWT verification.

The package does not independently verify JWT signatures, issuer claims, audience claims, or server-side revocation status.

A locally restorable session does not establish that a user remains authenticated or authorized by the backend.

Production authentication systems must implement appropriate server-side token verification, authorization, expiration enforcement, and revocation policies.

This project is a reference implementation, not a certified or independently audited authentication framework.

## Automated Testing

The project includes 49 automated XCTest cases.

| Test Suite | Tests |
|---|---:|
| AuthenticationServiceTests | 10 |
| JSONParserTests | 4 |
| JWTInspectorTests | 6 |
| KeychainManagerTests | 6 |
| NetworkClientTests | 14 |
| SessionManagerTests | 8 |
| SwiftSecureAuthenticationTests | 1 |
| **Total** | **49** |

Run the test suite from the repository root:

```bash
swift test
```

Latest verified result, December 7, 2026:

```text
Executed 49 tests, with 0 failures
```

Testing includes successful authentication, malformed responses, expired tokens, missing credentials, Keychain operations, session cleanup, HTTP response handling, and network failures.

## HTTPS Integration Testing

In addition to automated XCTest coverage, this repository includes a reproducible local HTTPS integration test suite.

### Prerequisites

- macOS 13 or later
- Swift 5.10 or later
- Python 3
- OpenSSL with support for the `-addext` option
- Bash
- Available local TCP port 8443

### Running the Integration Tests

From the repository root, execute:

```bash
./IntegrationTests/run.sh
```

The automated runner:

- Generates a temporary TLS certificate and private key.
- Starts a local Python HTTPS server.
- Builds and executes the Swift integration test client.
- Establishes a control HTTPS connection.
- Tests rejection of an HTTP 307 Temporary Redirect.
- Inspects server-side logs to detect unintended request forwarding.
- Terminates the test server and removes temporary test artifacts during cleanup.

### Verified Results

The integration suite passed locally on macOS on December 7, 2026.

- Test certificate successfully loaded.
- HTTPS connection successfully established.
- Redirect response rejected.
- Initial authentication POST request received by the server.
- No subsequent request observed at the redirect destination.
- Integration runner completed with exit code 0.

The experiment uses dummy authentication credentials and a temporary, locally trusted test certificate. The custom certificate trust configuration is isolated to the integration test client.

These results supplement mocked network tests with real HTTPS networking. They apply to the tested scenario and do not constitute comprehensive security validation.

## Future Improvements

- Continuous integration through GitHub Actions
- Additional concurrency and cancellation testing
- Expanded redirect and TLS failure scenarios
- Token refresh lifecycle management
- Additional platform compatibility testing

## Author

Luis Hernandez

Founder and developer of Evolroma.

This project reflects an interest in secure software architecture, Swift development, defensive programming, and reliable authentication systems.
