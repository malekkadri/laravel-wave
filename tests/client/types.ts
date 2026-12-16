import Echo from 'laravel-echo';
import { WaveConnector } from 'laravel-wave';

const echo = new Echo({ broadcaster: WaveConnector });
echo.channel('dashboard').listen('.dashboard.updated', (event: { status: string }) => {
    console.log(event.status);
});
echo.leave('dashboard');
