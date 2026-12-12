package io.github.fbt1k.target;

import java.util.concurrent.atomic.AtomicBoolean;

import org.springframework.boot.SpringApplication;
import org.springframework.boot.actuate.health.Health;
import org.springframework.boot.actuate.health.HealthIndicator;
import org.springframework.boot.autoconfigure.SpringBootApplication;
import org.springframework.stereotype.Component;
import org.springframework.web.bind.annotation.PostMapping;
import org.springframework.web.bind.annotation.RestController;

/**
 * Тестовая целевая система на порту 8081.
 *   POST /toggle/down  - /actuator/health отвечает 503 {"status":"DOWN"}
 *   POST /toggle/up    - /actuator/health отвечает 200 {"status":"UP"}
 *   POST /toggle/hang  - /actuator/health зависает (имитация таймаута)
 *   POST /toggle/unhang
 * Полное падение сервиса имитируется остановкой процесса (отказ соединения).
 */
@SpringBootApplication
public class TargetApplication {
    public static void main(String[] args) {
        SpringApplication.run(TargetApplication.class, args);
    }
}

@Component
class SwitchHealthIndicator implements HealthIndicator {
    final AtomicBoolean down = new AtomicBoolean(false);
    final AtomicBoolean hang = new AtomicBoolean(false);

    @Override
    public Health health() {
        if (hang.get()) {
            try { Thread.sleep(30_000); } catch (InterruptedException e) { Thread.currentThread().interrupt(); }
        }
        return down.get() ? Health.down().build() : Health.up().build();
    }
}

@RestController
class ToggleController {
    private final SwitchHealthIndicator indicator;

    ToggleController(SwitchHealthIndicator indicator) { this.indicator = indicator; }

    @PostMapping("/toggle/down")   String down()   { indicator.down.set(true);  return "health=DOWN"; }
    @PostMapping("/toggle/up")     String up()     { indicator.down.set(false); return "health=UP"; }
    @PostMapping("/toggle/hang")   String hang()   { indicator.hang.set(true);  return "health=HANG"; }
    @PostMapping("/toggle/unhang") String unhang() { indicator.hang.set(false); return "hang off"; }
}
