<?php

declare(strict_types=1);

namespace App\Exceptions;

use CodeIgniter\Debug\ExceptionHandlerInterface;
use CodeIgniter\Exceptions\PageNotFoundException;
use CodeIgniter\HTTP\Exceptions\HTTPException;
use CodeIgniter\HTTP\IncomingRequest;
use CodeIgniter\HTTP\RequestInterface;
use CodeIgniter\HTTP\ResponseInterface;
use CodeIgniter\Validation\Exceptions\ValidationException;
use Config\Services;
use Throwable;

final class ApiExceptionHandler implements ExceptionHandlerInterface
{
    private const SAFE_DB_ERROR_MESSAGE = 'Layanan database sementara tidak tersedia. Silakan coba lagi beberapa saat.';

    public function handle(
        Throwable $exception,
        RequestInterface $request,
        ResponseInterface $response,
        int $statusCode,
        int $exitCode,
    ): void {
        [$httpStatus, $errorCode, $publicMessage] = $this->mapException($exception, $statusCode);

        if ($httpStatus >= 500) {
            log_message('error', 'API Exception [{code}]: {message} in {file}:{line}', [
                'code'    => $errorCode,
                'message' => $exception->getMessage(),
                'file'    => $exception->getFile(),
                'line'    => $exception->getLine(),
            ]);
        }

        if ($request instanceof IncomingRequest) {
            try {
                $response = Services::cors()->addResponseHeaders($request, $response);
            } catch (Throwable) {
                // Jangan sampai error CORS menutupi respons JSON standar
            }
        }

        $response
            ->setStatusCode($httpStatus)
            ->setJSON([
                'status'  => 'error',
                'code'    => $errorCode,
                'message' => $publicMessage,
                'errors'  => null,
            ]);

        if (ENVIRONMENT !== 'testing') {
            $response->send();
            exit($exitCode);
        }
    }

    /**
     * @return array{0: int, 1: string, 2: string}
     */
    private function mapException(Throwable $exception, int $statusCode): array
    {
        if ($exception instanceof PageNotFoundException || $statusCode === 404) {
            return [404, 'NOT_FOUND', 'Sumber daya yang diminta tidak ditemukan.'];
        }

        if ($exception instanceof DatabaseHealthException) {
            return [503, 'SERVICE_UNAVAILABLE', self::SAFE_DB_ERROR_MESSAGE];
        }

        if ($exception instanceof ValidationException || $statusCode === 422) {
            return [422, 'VALIDATION_ERROR', 'Permintaan tidak valid. Periksa kembali field input Anda.'];
        }

        if ($statusCode === 405) {
            return [405, 'METHOD_NOT_ALLOWED', 'Metode HTTP tidak diizinkan untuk endpoint ini.'];
        }

        if ($exception instanceof HTTPException || ($statusCode >= 400 && $statusCode < 500)) {
            $safeCode = $statusCode >= 400 && $statusCode < 500 ? $statusCode : 400;

            return [$safeCode, 'BAD_REQUEST', 'Permintaan tidak dapat diproses.'];
        }

        return [
            500,
            'INTERNAL_SERVER_ERROR',
            'Terjadi kesalahan internal pada server. Hubungi tim pengembang dengan kode referensi.',
        ];
    }
}
