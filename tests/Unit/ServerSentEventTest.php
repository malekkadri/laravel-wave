<?php

use Qruto\Wave\Sse\ServerSentEvent;

it('uses a portable SSE wire format and preserves an immediate retry', function () {
    $event = new ServerSentEvent('dashboard.updated', '{"status":"ready"}', '123-0', 0);

    expect((string) $event)->toBe("event: dashboard.updated\nretry: 0\ndata: {\"status\":\"ready\"}\nid: 123-0\n\n");
});

it('can update a resumable event before sending the frame', function () {
    $event = new ServerSentEvent('status.changed', 'initial');

    expect((string) $event->setData('ready')->setId('42-0')->setRetry(1500))
        ->toBe("event: status.changed\nretry: 1500\ndata: ready\nid: 42-0\n\n");
});
