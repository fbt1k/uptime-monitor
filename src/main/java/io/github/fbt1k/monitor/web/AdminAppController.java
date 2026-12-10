package  io.github.fbt1k.monitor.web;

import jakarta.validation.Valid;
import org.springframework.http.HttpStatus;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import org.springframework.web.server.ResponseStatusException;
import io.github.fbt1k.monitor.model.MonitoredApp;
import io.github.fbt1k.monitor.repo.MonitoredAppRepository;
import io.github.fbt1k.monitor.web.dto.AppRequest;
import io.github.fbt1k.monitor.web.dto.AppResponse;

import java.net.URI;
import java.util.List;

/** Конфигурирование списка наблюдаемых приложений (только роль ADMIN). */
@RestController
@RequestMapping("/api/admin/apps")
public class AdminAppController {

    private final MonitoredAppRepository apps;

    public AdminAppController(MonitoredAppRepository apps) {
        this.apps = apps;
    }

    @PostMapping
    public ResponseEntity<AppResponse> create(@Valid @RequestBody AppRequest req) {
        if (apps.existsByName(req.name())) {
            throw new ResponseStatusException(HttpStatus.CONFLICT, "App already exists: " + req.name());
        }
        MonitoredApp saved = apps.save(new MonitoredApp(req.name(), req.healthUrl()));
        return ResponseEntity.created(URI.create("/api/admin/apps/" + saved.getId()))
                .body(AppResponse.of(saved));
    }

    @GetMapping
    public List<AppResponse> list() {
        return apps.findAll().stream().map(AppResponse::of).toList();
    }

    @DeleteMapping("/{id}")
    public ResponseEntity<Void> delete(@PathVariable Long id) {
        if (!apps.existsById(id)) {
            throw new ResponseStatusException(HttpStatus.NOT_FOUND, "App not found: " + id);
        }
        apps.deleteById(id);
        return ResponseEntity.noContent().build();
    }
}
