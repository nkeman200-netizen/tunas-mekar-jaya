<?php

declare(strict_types=1);

namespace App\DTO;

use DateTimeImmutable;
use DateTimeInterface;
use Throwable;

final readonly class AuthenticatedUser
{
    public function __construct(
        public int $id,
        public string $name,
        public string $email,
        public ?string $phone,
        public string $role,
        public bool $isActive,
        public int $tokenVersion,
        public string $createdAt,
    ) {
    }

    /**
     * @param array<string, mixed> $row
     */
    public static function fromRow(array $row): self
    {
        $phone = $row['phone'] ?? null;

        return new self(
            id: (int) ($row['id'] ?? 0),
            name: (string) ($row['name'] ?? ''),
            email: (string) ($row['email'] ?? ''),
            phone: ($phone === null || $phone === '') ? null : (string) $phone,
            role: (string) ($row['role'] ?? 'customer'),
            isActive: (int) ($row['is_active'] ?? 0) === 1,
            tokenVersion: max(1, (int) ($row['token_version'] ?? 1)),
            createdAt: (string) ($row['created_at'] ?? ''),
        );
    }

    /**
     * Serializer profil publik aman: tidak pernah mengekspos password_hash maupun token_version.
     *
     * @return array{
     *     id: int,
     *     name: string,
     *     email: string,
     *     phone: ?string,
     *     role: string,
     *     is_active: bool,
     *     created_at: string
     * }
     */
    public function toPublicArray(): array
    {
        return [
            'id'         => $this->id,
            'name'       => $this->name,
            'email'      => $this->email,
            'phone'      => $this->phone,
            'role'       => $this->role,
            'is_active'  => $this->isActive,
            'created_at' => $this->formatIso8601($this->createdAt),
        ];
    }

    private function formatIso8601(string $rawTimestamp): string
    {
        if ($rawTimestamp === '') {
            return (new DateTimeImmutable())->format(DateTimeInterface::ATOM);
        }

        $parsed = DateTimeImmutable::createFromFormat('Y-m-d H:i:s', $rawTimestamp);
        if ($parsed !== false) {
            return $parsed->format(DateTimeInterface::ATOM);
        }

        try {
            return (new DateTimeImmutable($rawTimestamp))->format(DateTimeInterface::ATOM);
        } catch (Throwable) {
            return (new DateTimeImmutable())->format(DateTimeInterface::ATOM);
        }
    }
}
