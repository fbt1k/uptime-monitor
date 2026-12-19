package io.github.fbt1k.monitor.web.dto;

import java.math.BigDecimal;

/** Строка сводного отчёта по доступности (результат хранимой функции availability_report). */
public record AppAvailability(Long appId, String appName, BigDecimal uptimePercent, long incidents) {
}
