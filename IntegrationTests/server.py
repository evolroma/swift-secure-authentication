
import ssl
from http.server import HTTPServer, BaseHTTPRequestHandler


class TestHandler(BaseHTTPRequestHandler):

    def do_GET(self):
        self.handle_request()

    def do_POST(self):
        self.handle_request()

    def handle_request(self):

        length = int(self.headers.get("Content-Length", 0))
        self.rfile.read(length)

        if self.path == "/health" and self.command == "GET":

            print("HTTPS CONTROL REQUEST RECEIVED", flush=True)

            self.send_body(200, b"HTTPS connection established")

        elif self.path == "/redirect" and self.command == "POST":

            print("INITIAL REDIRECT REQUEST RECEIVED", flush=True)

            self.send_response(307)
            self.send_header(
                "Location",
                "https://localhost:8443/destination"
            )
            self.send_header("Content-Length", "0")
            self.end_headers()

        elif self.path == "/destination":

            print("FAIL: REDIRECT WAS FOLLOWED", flush=True)

            self.send_body(200, b"Redirect followed")

        else:

            self.send_body(404, b"")

    def send_body(self, status, body):

        self.send_response(status)
        self.send_header("Content-Length", str(len(body)))
        self.end_headers()
        self.wfile.write(body)


server = HTTPServer(("127.0.0.1", 8443), TestHandler)

context = ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER)
context.load_cert_chain("cert.pem", "key.pem")

server.socket = context.wrap_socket(
    server.socket,
    server_side=True
)

print("HTTPS test server running on port 8443", flush=True)

try:
    server.serve_forever()
finally:
    server.server_close()
