import XCTest
@testable import TappNetworking

final class NetworkClientTests: XCTestCase {
    private let url = URL(string: "https://api.tapp.so/v1/test")!

    private func makeClient(data: Data?, statusCode: Int?, error: Error? = nil) -> NetworkClient {
        let response = statusCode.flatMap {
            HTTPURLResponse(url: url, statusCode: $0, httpVersion: nil, headerFields: nil)
        }
        let session = URLSessionStub(data: data, response: response, error: error)
        return NetworkClient(sessionConfiguration: SessionConfiguration(), session: session)
    }

    private func execute(_ client: NetworkClient) -> Result<Data, Error>? {
        var received: Result<Data, Error>?
        client.execute(request: URLRequest(url: url)) { received = $0 }
        return received
    }

    func testSuccessStatusReturnsData() throws {
        let body = Data(#"{"secret":"abc"}"#.utf8)
        let result = try XCTUnwrap(execute(makeClient(data: body, statusCode: 200)))
        XCTAssertEqual(try result.get(), body)
    }

    func testUnauthorizedStatusFailsWithStatusAndMessage() throws {
        let body = Data(#"{"message":"Unauthenticated."}"#.utf8)
        let result = try XCTUnwrap(execute(makeClient(data: body, statusCode: 401)))

        guard case .failure(let error) = result else { return XCTFail("Expected a failure") }
        let statusError = try XCTUnwrap(error as? HTTPStatusError)
        XCTAssertEqual(statusError, HTTPStatusError(statusCode: 401, message: "Unauthenticated."))
        XCTAssertTrue(statusError.isUnauthorized)
        XCTAssertTrue(statusError.localizedDescription.contains("401"))
        XCTAssertTrue(statusError.localizedDescription.contains("Unauthenticated."))
    }

    func testServerErrorStatusWithoutJSONBodyFails() throws {
        let result = try XCTUnwrap(execute(makeClient(data: Data("Bad Gateway".utf8), statusCode: 502)))

        guard case .failure(let error) = result else { return XCTFail("Expected a failure") }
        XCTAssertEqual(error as? HTTPStatusError, HTTPStatusError(statusCode: 502, message: nil))
    }

    func testServerErrorBodyIsStillReportedAsServerError() throws {
        let body = Data(#"{"error":true,"reason":"invalid"}"#.utf8)
        let result = try XCTUnwrap(execute(makeClient(data: body, statusCode: 400)))

        guard case .failure(let error) = result else { return XCTFail("Expected a failure") }
        XCTAssertEqual(error as? ServerError, ServerError(error: true, reason: "invalid"))
    }

    func testTransportErrorIsPassedThrough() throws {
        let transportError = URLError(.notConnectedToInternet)
        let result = try XCTUnwrap(execute(makeClient(data: nil, statusCode: nil, error: transportError)))

        guard case .failure(let error) = result else { return XCTFail("Expected a failure") }
        XCTAssertEqual((error as? URLError)?.code, .notConnectedToInternet)
    }

    func testNonHTTPResponseReturnsData() throws {
        let body = Data("{}".utf8)
        let result = try XCTUnwrap(execute(makeClient(data: body, statusCode: nil)))
        XCTAssertEqual(try result.get(), body)
    }
}

private struct URLSessionStub: URLSessionProtocol {
    let data: Data?
    let response: URLResponse?
    let error: Error?

    func internalDataTask(with request: URLRequest, taskCompletion: @escaping DataTaskCompletion) -> URLSessionDataTaskProtocol {
        return DataTaskStub { taskCompletion(data, response, error) }
    }
}

private struct DataTaskStub: URLSessionDataTaskProtocol {
    let onResume: () -> Void
    var identifier: Int { 1 }
    func resume() { onResume() }
    func cancel() {}
}
