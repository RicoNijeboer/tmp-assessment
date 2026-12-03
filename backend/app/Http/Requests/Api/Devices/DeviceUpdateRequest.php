<?php

namespace App\Http\Requests\Api\Devices;

use App\Models\Device;
use Illuminate\Contracts\Validation\ValidationRule;
use Illuminate\Foundation\Http\FormRequest;

class DeviceUpdateRequest extends FormRequest
{
    /** The longest name a device can have, in characters. */
    public const NAME_MAX_LENGTH = 40;

    /**
     * Any device the caller does not own is a 404 rather than a 403, so ids
     * cannot be probed for existence.
     *
     * Checked here rather than in the controller, because this runs before
     * the rules do: otherwise a 422 for a bad name would still tell a
     * stranger that the device exists.
     */
    public function authorize(): bool
    {
        $device = $this->route('device');

        abort_unless($device instanceof Device && $this->user()?->can('update', $device) === true, 404);

        return true;
    }

    /**
     * Spaces around the name do not count: Laravel's TrimStrings middleware
     * has removed them before these rules run, and its
     * ConvertEmptyStringsToNull makes a name of only spaces fail `required`.
     *
     * @return array<string, ValidationRule|array<mixed>|string>
     */
    public function rules(): array
    {
        return [
            'name' => [
                'required',
                'string',
                'max:' . self::NAME_MAX_LENGTH,
            ],
        ];
    }

    /**
     * The new name, without the spaces around it.
     */
    public function name(): string
    {
        return $this->string('name')->toString();
    }
}
