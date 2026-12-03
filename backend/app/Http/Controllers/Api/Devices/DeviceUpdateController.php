<?php

namespace App\Http\Controllers\Api\Devices;

use App\Actions\Api\Devices\UpdateDeviceAction;
use App\Http\Requests\Api\Devices\DeviceUpdateRequest;
use App\Http\Resources\Api\Devices\DeviceResource;
use App\Models\Device;

class DeviceUpdateController
{
    /**
     * Rename a device
     *
     * Gives one of the caller's devices a name of their own and returns the
     * device as it is now. Only `name` can be changed.
     *
     * Any device the caller does not own is a 404; DeviceUpdateRequest sees to
     * that before it validates the name.
     */
    public function __invoke(
        DeviceUpdateRequest $request,
        Device $device,
        UpdateDeviceAction $action,
    ): DeviceResource {
        return new DeviceResource($action->execute($device, $request->name()));
    }
}
