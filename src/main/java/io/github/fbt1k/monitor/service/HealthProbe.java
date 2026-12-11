package io.github.fbt1k.monitor.service;

import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;

import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

import io.github.fbt1k.monitor.model.CheckStatus;
import io.github.fbt1k.monitor.model.FailureReason;

import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.net.http.HttpTimeoutException;
import java.time.Duration;


/**
 * Один опрос /actuator/health целевого приложения.
 * Различает: сервис ответил UP, сервис ответил DOWN, сервис не ответил / ответил некорректно.
 */
@Component
public class HealthProbe {
    private final HttpClient client;
    private final Duration timeout;
    private final ObjectMapper mapper;

    @Autowired
    public HealthProbe(@Value("${monitor.http-timeout-seconds:5}") long timeoutSeconds, ObjectMapper mapper) {
        this(Duration.ofSeconds(timeoutSeconds), mapper);
    }

    public HealthProbe(Duration timeout, ObjectMapper mapper){
        this.timeout = timeout;
        this.mapper = mapper;
        this.client = HttpClient.newBuilder().connectTimeout(timeout).build();
    }

        public ProbeResult probe(String url) {
        long start = System.nanoTime();
        try {
            HttpRequest request = HttpRequest.newBuilder(URI.create(url))
                    .timeout(timeout)
                    .header("Accept", "application/json")
                    .GET().build();
            HttpResponse<String> response = client.send(request, HttpResponse.BodyHandlers.ofString());
            return classify(response.statusCode(), response.body(), elapsedMs(start));
        } catch (HttpTimeoutException e) {
            return unreachable(null, elapsedMs(start), FailureReason.TIMEOUT, "Timeout: " + e.getMessage());
        } catch (IOException e) {
            return unreachable(null, elapsedMs(start), FailureReason.CONNECTION_ERROR, e.toString());
        } catch (InterruptedException e) {
            Thread.currentThread().interrupt();
            return unreachable(null, elapsedMs(start), FailureReason.CONNECTION_ERROR, "Interrupted");
        } catch (IllegalArgumentException e) {
            return unreachable(null, elapsedMs(start), FailureReason.INVALID_RESPONSE, "Bad URL: " + e.getMessage());
        }
    }

    private ProbeResult classify(int code, String body, long ms) {
        String status = parseStatus(body);
        if ("UP".equals(status) && code >= 200 && code < 300) {
            return new ProbeResult(CheckStatus.UP, code, ms, null, null);
        }
        if ("DOWN".equals(status) || "OUT_OF_SERVICE".equals(status)) {
            // Actuator отвечает 503 с телом {"status":"DOWN"}: сервис ответил, но сообщил о проблеме
            return new ProbeResult(CheckStatus.DOWN, code, ms, FailureReason.SERVICE_DOWN, "status=" + status);
        }
        if (code >= 500) {
            return unreachable(code, ms, FailureReason.HTTP_5XX, "HTTP " + code);
        }
        if (code >= 400) {
            return unreachable(code, ms, FailureReason.HTTP_4XX, "HTTP " + code);
        }
        return unreachable(code, ms, FailureReason.INVALID_RESPONSE, "Unexpected body: " + abbreviate(body));
    }

        private String parseStatus(String body) {
        try {
            JsonNode node = mapper.readTree(body);
            JsonNode status = node == null ? null : node.get("status");
            return status != null && status.isTextual() ? status.asText() : null;
        } catch (IOException e) {
            return null;
        }
    }

    private static ProbeResult unreachable(Integer code, long ms, FailureReason reason, String message) {
        return new ProbeResult(CheckStatus.UNREACHABLE, code, ms, reason, message);
    }

    private static long elapsedMs(long startNanos) {
        return (System.nanoTime() - startNanos) / 1_000_000;
    }

    private static String abbreviate(String s) {
        if (s == null) return "";
        return s.length() > 100 ? s.substring(0, 100) : s;
    }
}
