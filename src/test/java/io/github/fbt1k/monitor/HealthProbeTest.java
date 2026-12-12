package io.github.fbt1k.monitor;

import java.io.IOException;
import java.io.OutputStream;
import java.net.InetSocketAddress;
import java.net.ServerSocket;
import java.nio.charset.StandardCharsets;
import java.time.Duration;

import org.junit.jupiter.api.AfterEach;
import static org.junit.jupiter.api.Assertions.assertEquals;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.sun.net.httpserver.HttpServer;

import io.github.fbt1k.monitor.model.CheckStatus;
import io.github.fbt1k.monitor.model.FailureReason;
import io.github.fbt1k.monitor.service.HealthProbe;
import io.github.fbt1k.monitor.service.ProbeResult;

/** Проверяет, что система различает: UP, "сервис ответил DOWN", таймаут, отказ соединения, 5xx, мусорный ответ. */
class HealthProbeTest {

    private HttpServer server;
    private HealthProbe probe;
    private String baseUrl;

    @BeforeEach
    void setUp() throws IOException {
        server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        baseUrl = "http://127.0.0.1:" + server.getAddress().getPort();
        probe = new HealthProbe(Duration.ofSeconds(1), new ObjectMapper());
        reply("/up", 200, "{\"status\":\"UP\"}");
        reply("/down", 503, "{\"status\":\"DOWN\"}");
        reply("/err", 500, "oops");
        reply("/junk", 200, "<html>hello</html>");
        server.createContext("/slow", ex -> {
            try { Thread.sleep(2500); } catch (InterruptedException ignored) { }
            ex.sendResponseHeaders(200, -1);
            ex.close();
        });
        server.start();
    }

    @AfterEach
    void tearDown() {
        server.stop(0);
    }

    private void reply(String path, int code, String body) {
        server.createContext(path, ex -> {
            byte[] bytes = body.getBytes(StandardCharsets.UTF_8);
            ex.getResponseHeaders().add("Content-Type", "application/json");
            ex.sendResponseHeaders(code, bytes.length);
            try (OutputStream os = ex.getResponseBody()) { os.write(bytes); }
        });
    }

    @Test
    void up() {
        ProbeResult r = probe.probe(baseUrl + "/up");
        assertEquals(CheckStatus.UP, r.status());
    }

    @Test
    void serviceAnsweredDown() {
        ProbeResult r = probe.probe(baseUrl + "/down");
        assertEquals(CheckStatus.DOWN, r.status());
        assertEquals(FailureReason.SERVICE_DOWN, r.reason());
        assertEquals(503, r.httpCode());
    }

    @Test
    void http5xxWithoutHealthBody() {
        ProbeResult r = probe.probe(baseUrl + "/err");
        assertEquals(CheckStatus.UNREACHABLE, r.status());
        assertEquals(FailureReason.HTTP_5XX, r.reason());
    }

    @Test
    void invalidResponse() {
        ProbeResult r = probe.probe(baseUrl + "/junk");
        assertEquals(CheckStatus.UNREACHABLE, r.status());
        assertEquals(FailureReason.INVALID_RESPONSE, r.reason());
    }

    @Test
    void timeout() {
        ProbeResult r = probe.probe(baseUrl + "/slow");
        assertEquals(CheckStatus.UNREACHABLE, r.status());
        assertEquals(FailureReason.TIMEOUT, r.reason());
    }

    @Test
    void connectionRefused() throws IOException {
        int freePort;
        try (ServerSocket s = new ServerSocket(0)) { freePort = s.getLocalPort(); }
        ProbeResult r = probe.probe("http://127.0.0.1:" + freePort + "/actuator/health");
        assertEquals(CheckStatus.UNREACHABLE, r.status());
        assertEquals(FailureReason.CONNECTION_ERROR, r.reason());
    }
}
