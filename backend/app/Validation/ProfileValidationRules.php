<?php

declare(strict_types=1);

namespace App\Validation;

final class ProfileValidationRules
{
    /**
     * @return array<string, list<string>>
     */
    public static function update(): array
    {
        return [
            'name'  => ['required', 'string', 'min_length[2]', 'max_length[120]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]'],
            'phone' => ['permit_empty', 'string', 'min_length[8]', 'max_length[20]', 'regex_match[/^(?=(?:\D*\d){8,})\+?[0-9\s\-()]{8,20}$/]'],
        ];
    }
}
