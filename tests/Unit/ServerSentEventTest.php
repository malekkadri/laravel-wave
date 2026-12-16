<?php

use Qruto\Wave\Sse\ServerSentEvent;

it('uses a portable SSE wire format and preserves an immediate retry', function () {
    $event = new ServerSentEvent('dashboard.updated', '{"status":"ready"}', '123-0', 0);

    expect((string) $event)->toBe("event: dashboard.updated\nretry: 0\ndata: {\"status\":\"ready\"}\nid: 123-0\n\n");
});
