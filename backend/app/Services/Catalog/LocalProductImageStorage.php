<?php

declare(strict_types=1);

namespace App\Services\Catalog;

use App\Exceptions\ApiDomainException;
use CodeIgniter\HTTP\Files\UploadedFile;
use finfo;

final class LocalProductImageStorage implements ProductImageStorageInterface
{
    public const MAX_BYTES = 2097152; // 2 MB
    public const MAX_DIMENSION = 6000;

    /** @var array<string, array{ext: string, imageType: int}> */
    private const ALLOWED_MIMES = [
        'image/jpeg' => ['ext' => 'jpg', 'imageType' => IMAGETYPE_JPEG],
        'image/png'  => ['ext' => 'png', 'imageType' => IMAGETYPE_PNG],
        'image/webp' => ['ext' => 'webp', 'imageType' => IMAGETYPE_WEBP],
    ];

    private readonly string $baseDirectory;
    private readonly string $publicPrefix;

    public function __construct(?string $baseDirectory = null, string $publicPrefix = '/uploads/products')
    {
        $this->baseDirectory = rtrim(
            $baseDirectory ?? (FCPATH . 'uploads' . DIRECTORY_SEPARATOR . 'products'),
            '\\/',
        );
        $this->publicPrefix = '/' . trim($publicPrefix, '/');
    }

    public function store(UploadedFile $file): string
    {
        $isTestingCli = ENVIRONMENT === 'testing' && PHP_SAPI === 'cli';
        $validUpload  = $isTestingCli
            ? ($file->getError() === UPLOAD_ERR_OK && ! $file->hasMoved())
            : $file->isValid();

        if (! $validUpload) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Berkas gambar tidak valid atau gagal diunggah.',
                422,
                ['image' => 'Berkas gambar tidak valid atau gagal diunggah.'],
            );
        }

        $size = (int) $file->getSize();
        if ($size <= 0 || $size > self::MAX_BYTES) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Ukuran gambar maksimal 2 MB.',
                422,
                ['image' => 'Ukuran gambar harus antara 1 byte hingga 2 MB.'],
            );
        }

        $tmpPath = $file->getTempName();
        if ($tmpPath === '' || ! is_file($tmpPath)) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Berkas sementara gambar tidak ditemukan.',
                422,
                ['image' => 'Berkas gambar tidak dapat dibaca.'],
            );
        }

        $finfo = new finfo(FILEINFO_MIME_TYPE);
        $mime  = (string) ($finfo->file($tmpPath) ?: '');

        if (! isset(self::ALLOWED_MIMES[$mime])) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Format gambar hanya mendukung JPG, PNG, atau WebP.',
                422,
                ['image' => 'Format gambar tidak didukung. Gunakan JPG, PNG, atau WebP.'],
            );
        }

        $imageInfo = @getimagesize($tmpPath);
        $expected  = self::ALLOWED_MIMES[$mime];
        if (
            $imageInfo === false
            || ($imageInfo[2] ?? 0) !== $expected['imageType']
            || ($imageInfo[0] ?? 0) <= 0
            || ($imageInfo[1] ?? 0) <= 0
            || $imageInfo[0] > self::MAX_DIMENSION
            || $imageInfo[1] > self::MAX_DIMENSION
        ) {
            throw new ApiDomainException(
                'VALIDATION_ERROR',
                'Konten gambar rusak atau dimensi melebihi batas 6000x6000 px.',
                422,
                ['image' => 'Berkas gambar tidak valid atau dimensinya melebihi batas.'],
            );
        }

        if (! is_dir($this->baseDirectory) && ! mkdir($this->baseDirectory, 0775, true) && ! is_dir($this->baseDirectory)) {
            throw new ApiDomainException(
                'INTERNAL_SERVER_ERROR',
                'Direktori penyimpanan gambar tidak tersedia.',
                500,
            );
        }

        $filename = bin2hex(random_bytes(16)) . '.' . $expected['ext'];
        if ($isTestingCli && ! is_uploaded_file($tmpPath)) {
            $target = $this->baseDirectory . DIRECTORY_SEPARATOR . $filename;
            if (! @rename($tmpPath, $target)) {
                throw new ApiDomainException('INTERNAL_SERVER_ERROR', 'Gagal menyimpan berkas gambar.', 500);
            }
        } else {
            $file->move($this->baseDirectory, $filename, true);
        }

        return $this->publicPrefix . '/' . $filename;
    }

    public function delete(string $imageUrl): void
    {
        $pattern = '#^' . preg_quote($this->publicPrefix, '#') . '/([0-9a-f]{32}\.(?:jpg|png|webp))$#';
        if (preg_match($pattern, $imageUrl, $matches) !== 1) {
            return;
        }

        $realBase = realpath($this->baseDirectory);
        if ($realBase === false) {
            return;
        }

        $candidate = $realBase . DIRECTORY_SEPARATOR . $matches[1];
        $realTarget = realpath($candidate);
        if ($realTarget === false) {
            return;
        }

        $normalizedBase = rtrim($realBase, '\\/') . DIRECTORY_SEPARATOR;
        if (! str_starts_with($realTarget, $normalizedBase) || ! is_file($realTarget)) {
            return;
        }

        @unlink($realTarget);
    }
}
