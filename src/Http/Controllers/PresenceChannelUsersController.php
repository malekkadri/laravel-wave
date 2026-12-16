<?php

namespace Qruto\Wave\Http\Controllers;

use Illuminate\Contracts\Auth\Authenticatable;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Routing\Controller;
use Illuminate\Support\Facades\Broadcast;
use Illuminate\Support\Str;
use Qruto\Wave\BroadcastingUserIdentifier;
use Qruto\Wave\Events\PresenceChannelJoinEvent;
use Qruto\Wave\Events\PresenceChannelLeaveEvent;
use Qruto\Wave\Storage\PresenceChannelUsersRepository;

class PresenceChannelUsersController extends Controller
{
    use BroadcastingUserIdentifier;

    /** @var array<string, mixed> */
    protected array $userInfo;

    public function __construct(protected PresenceChannelUsersRepository $repository)
    {
        $this->middleware((function ($request, $next) {
            $this->userInfo = json_decode(Broadcast::auth($request), true, 512, JSON_THROW_ON_ERROR)['channel_data']['user_info'];

            if ($request->has('socket_id')) {
                $request->headers->set('X-Socket-Id', $request->socket_id);
            }

            return $next($request);
        }));
    }

    /** @return JsonResponse */
    public function index()
    {
        return response()->json($this->repository->getUsers(request()->channel_name));
    }

    /** @return JsonResponse */
    public function store(Request $request)
    {
        [$user, $socket] = $this->presenceContext($request);

        if ($this->repository->join($request->channel_name, $user, $this->userInfo, $socket)) {
            broadcast(new PresenceChannelJoinEvent($this->userKey($user), $this->userInfo, Str::after($request->channel_name, 'presence-')))->toOthers();
        }

        return response()->json([
            '_token' => csrf_token(),
            'users' => $this->repository->getUsers($request->channel_name),
        ]);
    }

    /** @return JsonResponse */
    public function destroy(Request $request)
    {
        [$user, $socket] = $this->presenceContext($request);

        if ($this->repository->leave($request->channel_name, $user, $socket)) {
            broadcast(new PresenceChannelLeaveEvent($this->userKey($user), $this->userInfo, Str::after($request->channel_name, 'presence-')))->toOthers();
        }

        return response()->json($this->repository->getUsers($request->channel_name));
    }

    /** @return array{Authenticatable, string} */
    private function presenceContext(Request $request): array
    {
        $user = $request->user();
        $socket = Broadcast::socket($request);

        abort_unless($user instanceof Authenticatable, 403);
        abort_if($socket === null || $socket === '', 422, 'A Wave socket ID is required.');

        return [$user, $socket];
    }
}
