<?php

declare(strict_types=1);

namespace App\Traits;

use CodeIgniter\HTTP\ResponseInterface;

trait ApiResponseTrait
{
    /**
     * @param array<string, string>      $links
     * @param array<string, mixed>|null  $meta
     */
    protected function respondSuccess(
        mixed $data,
        string $message = 'OK',
        int $statusCode = 200,
        array $links = [],
        ?array $meta = null,
    ): ResponseInterface {
        $payload = [
            'status'  => 'success',
            'message' => $message,
            'data'    => $data,
            'links'   => $links === [] ? (object) [] : $links,
        ];

        if ($meta !== null) {
            $payload['meta'] = $meta;
        }

        return $this->response
            ->setStatusCode($statusCode)
            ->setJSON($payload);
    }

    /**
     * @param array<string, string>|null $errors
     */
    protected function respondError(
        string $code,
        string $message,
        int $statusCode = 400,
        ?array $errors = null,
    ): ResponseInterface {
        return $this->response
            ->setStatusCode($statusCode)
            ->setJSON([
                'status'  => 'error',
                'code'    => $code,
                'message' => $message,
                'errors'  => ($errors === null || $errors === []) ? null : $errors,
            ]);
    }

    /**
     * @param list<mixed>           $items
     * @param array<string, string> $links
     */
    protected function respondPaginated(
        array $items,
        int $page,
        int $perPage,
        int $total,
        string $message = 'OK',
        array $links = [],
    ): ResponseInterface {
        $safePerPage = max(1, $perPage);
        $safePage    = max(1, $page);
        $safeTotal   = max(0, $total);
        $totalPages  = $safeTotal === 0 ? 0 : (int) ceil($safeTotal / $safePerPage);

        return $this->respondSuccess(
            $items,
            $message,
            200,
            $links,
            [
                'page'       => $safePage,
                'perPage'    => $safePerPage,
                'total'      => $safeTotal,
                'totalPages' => $totalPages,
            ],
        );
    }
}
