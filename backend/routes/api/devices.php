<?php

use App\Http\Controllers\Api\Devices\DeviceIndexController;
use App\Http\Controllers\Api\Devices\DeviceReadingsController;
use App\Http\Controllers\Api\Devices\DeviceUpdateController;
use Illuminate\Support\Facades\Route;

// Guarded on the group rather than per route, so a new endpoint is
// authenticated by default instead of by remembering to say so. Which devices
// a caller reaches is decided per endpoint: the list is scoped to the user,
// a single device is checked against DevicePolicy (404 when it is not theirs).
Route::group(['prefix' => 'v1', 'as' => 'v1.'], function () {
    Route::group(['prefix' => 'devices', 'as' => 'devices.', 'middleware' => 'auth:sanctum'], function () {
        Route::get('/', DeviceIndexController::class)
            ->name('index');

        Route::patch('{device}', DeviceUpdateController::class)
            ->name('update');

        Route::get('{device}/readings', DeviceReadingsController::class)
            ->name('readings');
    });
});
