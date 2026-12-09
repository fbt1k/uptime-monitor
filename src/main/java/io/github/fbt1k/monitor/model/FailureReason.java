package io.github.fbt1k.monitor.model;

public enum FailureReason {
    SERVICE_DOWN,      // сервис штатно ответил {"status":"DOWN"}
    TIMEOUT,           // нет ответа за отведённое время
    CONNECTION_ERROR,  // отказ соединения, DNS и т.п.
    HTTP_5XX,          // ответ 5xx без корректного тела health
    HTTP_4XX,          // ответ 4xx
    INVALID_RESPONSE   // тело ответа не соответствует формату health
}

