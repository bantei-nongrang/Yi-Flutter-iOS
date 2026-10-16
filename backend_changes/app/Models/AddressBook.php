<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

class AddressBook extends Model
{
    use HasFactory;

    protected $fillable = [
        'user_id',
        'full_name',
        'phone_number',
        'house_flat_no',
        'address_line_1',
        'address_line_2',
        'latitude',
        'longitude',
        'locality',
        'city',
        'state',
        'country',
        'district',
        'pin_code',
        'landmark',
        'is_active',
        'is_primary'
    ];

    public function User(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }
}
