# Application integrations

Create one Echo instance per page or app session using the [README configuration](../README.md). Match custom event names with an initial dot in Echo. Share connection ownership so unmounting one view does not close channels used elsewhere.

## Vue

~~~js
import { onMounted, onUnmounted, ref } from 'vue';
import { echo } from './echo';

const status = ref('loading');
onMounted(() => {
    echo.channel('dashboard').listen('.dashboard.updated', (event) => {
        status.value = event.status;
    });
});
onUnmounted(() => echo.leave('dashboard'));
~~~

## React

~~~js
import { useEffect, useState } from 'react';
import { echo } from './echo';

export function DashboardStatus() {
    const [status, setStatus] = useState('loading');
    useEffect(() => {
        echo.channel('dashboard').listen('.dashboard.updated', (event) => {
            setStatus(event.status);
        });
        return () => echo.leave('dashboard');
    }, []);
    return status;
}
~~~

These examples assume each component is the sole subscriber to its channel. Move subscriptions to a shared app-level store if several views need the same channel. The connector and generated bootstrap are covered by integration checks. The framework examples still need application-level browser verification.

## Live dashboards and notifications

Fetch an initial snapshot and reconcile on reconnect. Include a stable record ID and business revision in events if the UI must tolerate duplicates and out-of-order updates. Put sensitive updates on a tenant- or user-scoped private channel with a corresponding Laravel authorization callback. Laravel broadcast notifications can use the standard Echo `notification` listener on the notifiable’s private channel. Match the channel name to the model’s `receivesBroadcastNotificationsOn` result.

## AI job status

Broadcast coarse progress for queued application jobs over a private channel scoped to the job owner. Keep detailed results behind an authenticated application endpoint. High-frequency token streaming has separate buffering, ordering and throughput requirements that this project has yet to qualify.
