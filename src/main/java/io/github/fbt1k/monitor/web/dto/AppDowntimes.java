 package io.github.fbt1k.monitor.web.dto;
import java.util.List;

public record AppDowntimes(Long appId, String appName, List<DowntimeInterval> downtimes) {
}