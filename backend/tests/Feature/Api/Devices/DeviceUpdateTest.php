<?php

use App\Enums\DeviceType;
use App\Models\Device;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

beforeEach(function () {
    $this->user = User::factory()->create();
    $this->device = Device::factory()->for($this->user)->create([
        'name'         => 'Thuisbatterij',
        'type'         => DeviceType::Battery,
        'online'       => true,
        'installed_at' => '2026-10-12T08:30:00Z',
    ]);
});

test('guests cannot rename a device', function () {
    $this->patchJson(route('v1.devices.update', $this->device), ['name' => 'Batterij schuur'])
        ->assertUnauthorized();

    expect($this->device->refresh()->name)->toBe('Thuisbatterij');
});

test('a user renames their own device and gets it back in the documented shape', function () {
    Sanctum::actingAs($this->user);

    $this->patchJson(route('v1.devices.update', $this->device), ['name' => 'Batterij schuur'])
        ->assertSuccessful()
        ->assertExactJson(['data' => [
            'id'           => $this->device->id,
            'name'         => 'Batterij schuur',
            'type'         => 'battery',
            'online'       => true,
            'installed_at' => '2026-10-12T08:30:00Z',
        ]]);

    expect($this->device->refresh()->name)->toBe('Batterij schuur');
});

test('the new name shows up in the list of devices', function () {
    Sanctum::actingAs($this->user);

    $this->patchJson(route('v1.devices.update', $this->device), ['name' => 'Batterij schuur'])
        ->assertSuccessful();

    $this->getJson(route('v1.devices.index'))
        ->assertSuccessful()
        ->assertJsonPath('data.0.name', 'Batterij schuur');
});

test('a device of another user is a 404, not a 403, and keeps its name', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->patchJson(route('v1.devices.update', $this->device), ['name' => 'Gekaapt'])
        ->assertNotFound();

    expect($this->device->refresh()->name)->toBe('Thuisbatterij');
});

test('a device of another user is a 404 whatever the name, so its existence does not leak', function () {
    Sanctum::actingAs(User::factory()->create());

    // A 422 here would tell a stranger that the device exists.
    $this->patchJson(route('v1.devices.update', $this->device), ['name' => ''])
        ->assertNotFound();
});

test('a device that does not exist is a 404', function () {
    Sanctum::actingAs($this->user);

    $this->patchJson(route('v1.devices.update', ['device' => 999999]), ['name' => 'Batterij schuur'])
        ->assertNotFound();
});

test('spaces around the name do not count', function () {
    Sanctum::actingAs($this->user);

    // 40 characters, plus spaces that would take it over the limit.
    $name = str_repeat('a', 40);

    $this->patchJson(route('v1.devices.update', $this->device), ['name' => "  {$name}  "])
        ->assertSuccessful()
        ->assertJsonPath('data.name', $name);

    expect($this->device->refresh()->name)->toBe($name);
});

test('the name is required, a string and at most 40 characters', function (array $payload) {
    Sanctum::actingAs($this->user);

    $this->patchJson(route('v1.devices.update', $this->device), $payload)
        ->assertStatus(422)
        ->assertJsonValidationErrors(['name']);

    expect($this->device->refresh()->name)->toBe('Thuisbatterij');
})->with([
    'missing'       => [[]],
    'null'          => [['name' => null]],
    'empty'         => [['name' => '']],
    'only spaces'   => [['name' => '   ']],
    'a number'      => [['name' => 12345]],
    'a list'        => [['name' => ['Batterij schuur']]],
    '41 characters' => [['name' => str_repeat('a', 41)]],
]);

test('the limit counts characters, not bytes', function () {
    Sanctum::actingAs($this->user);

    // 40 characters, 80 bytes in UTF-8.
    $name = str_repeat('é', 40);

    $this->patchJson(route('v1.devices.update', $this->device), ['name' => $name])
        ->assertSuccessful()
        ->assertJsonPath('data.name', $name);
});

test('only the name can be changed', function () {
    Sanctum::actingAs($this->user);

    $this->patchJson(route('v1.devices.update', $this->device), [
        'name'         => 'Batterij schuur',
        'type'         => 'heat_pump',
        'online'       => false,
        'installed_at' => '2020-01-01T00:00:00Z',
        'user_id'      => User::factory()->create()->id,
    ])->assertSuccessful();

    $device = $this->device->refresh();

    expect($device->name)->toBe('Batterij schuur')
        ->and($device->type)->toBe(DeviceType::Battery)
        ->and($device->online)->toBeTrue()
        ->and($device->installed_at->toIso8601ZuluString())->toBe('2026-10-12T08:30:00Z')
        ->and($device->user_id)->toBe($this->user->id);
});
