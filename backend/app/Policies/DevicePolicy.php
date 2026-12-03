<?php

namespace App\Policies;

use App\Models\Device;
use App\Models\User;

class DevicePolicy
{
    /**
     * A customer sees only the devices they own. Controllers turn a refusal
     * into a 404 rather than a 403, so a device id cannot be probed for
     * existence.
     */
    public function view(User $user, Device $device): bool
    {
        return $device->user_id === $user->id;
    }

    /**
     * A customer changes only the devices they own. As with viewing, a refusal
     * becomes a 404.
     */
    public function update(User $user, Device $device): bool
    {
        return $device->user_id === $user->id;
    }
}
