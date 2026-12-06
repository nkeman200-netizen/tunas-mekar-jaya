<?php

declare(strict_types=1);

namespace App\Validation;

final class AddressValidationRules
{
    /**
     * @return array<string, list<string>>
     */
    public static function upsert(): array
    {
        return [
            'label'           => ['permit_empty', 'string', 'max_length[60]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]'],
            'recipient_name'  => ['required', 'string', 'min_length[2]', 'max_length[120]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]'],
            'recipient_phone' => ['required', 'string', 'min_length[8]', 'max_length[20]', 'regex_match[/^(?=(?:\D*\d){8,})\+?[0-9\s\-()]{8,20}$/]'],
            'province_id'     => ['required', 'is_natural_no_zero', 'less_than_equal_to[4294967295]'],
            'city_id'         => ['required', 'is_natural_no_zero', 'less_than_equal_to[4294967295]'],
            'subdistrict_id'  => ['required', 'is_natural_no_zero', 'less_than_equal_to[4294967295]'],
            'postal_code'     => ['permit_empty', 'string', 'regex_match[/^\d{5}$/]'],
            'full_address'    => ['required', 'string', 'min_length[5]', 'max_length[1000]', 'regex_match[/^[^\x00-\x08\x0B\x0C\x0E-\x1F\x7F]+$/u]'],
            'handling_notes'  => ['permit_empty', 'string', 'max_length[255]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]'],
        ];
    }
}
