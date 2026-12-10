package  io.github.fbt1k.monitor.web.dto;

import java.math.BigDecimal;
import java.time.Instant;

/** uptimePercent = null, если приложение появилось в системе позже конца интервала. */
public record UptimeStats(Long appId, String appName, Instant from, Instant to,
                          BigDecimal uptimePercent, long downtimeSeconds) {
}