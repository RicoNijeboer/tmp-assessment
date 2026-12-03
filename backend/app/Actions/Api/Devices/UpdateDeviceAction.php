<?php

namespace App\Actions\Api\Devices;

use App\Models\Device;

class UpdateDeviceAction
{
    /**
     * Gives [device] the name its owner chose.
     *
     * The name is the only thing a customer can change about a device; its
     * type, status and installation date are facts the customer has no say in.
     */
    public function execute(Device $device, string $name): Device
    {
        $device->update(['name' => $name]);

        return $device;
    }
}
