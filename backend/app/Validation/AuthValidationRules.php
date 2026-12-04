<?php

declare(strict_types=1);

namespace App\Validation;

final class AuthValidationRules
{
    /**
     * @return array<string, list<string>>
     */
    public static function register(): array
    {
        return [
            'name'     => ['required', 'string', 'min_length[2]', 'max_length[120]', 'regex_match[/^[^\r\n\x00-\x1F\x7F]+$/u]'],
            'email'    => ['required', 'string', 'valid_email', 'max_length[191]'],
            'password' => ['required', 'string', 'min_length[8]', 'max_length[72]'],
            'phone'    => ['permit_empty', 'string', 'max_length[20]'],
        ];
    }

    /**
     * @return array<string, list<string>>
     */
    public static function login(): array
    {
        return [
            'email'    => ['required', 'string', 'valid_email', 'max_length[191]'],
            'password' => ['required', 'string', 'min_length[1]', 'max_length[72]'],
        ];
    }

    /**
     * @return array<string, list<string>>
     */
    public static function refreshToken(): array
    {
        return [
            'refresh_token' => ['required', 'string', 'min_length[32]', 'max_length[128]'],
        ];
    }

    /**
     * @return array<string, list<string>>
     */
    public static function forgotPassword(): array
    {
        return [
            'email' => ['required', 'string', 'valid_email', 'max_length[191]'],
        ];
    }

    /**
     * @return array<string, list<string>>
     */
    public static function resetPassword(): array
    {
        return [
            'email'        => ['required', 'string', 'valid_email', 'max_length[191]'],
            'otp'          => ['required', 'string', 'exact_length[6]', 'regex_match[/^\d{6}$/]'],
            'new_password' => ['required', 'string', 'min_length[8]', 'max_length[72]'],
        ];
    }

    /**
     * @return array<string, list<string>>
     */
    public static function changePassword(): array
    {
        return [
            'current_password' => ['required', 'string', 'min_length[1]', 'max_length[72]'],
            'new_password'     => ['required', 'string', 'min_length[8]', 'max_length[72]'],
        ];
    }
}
