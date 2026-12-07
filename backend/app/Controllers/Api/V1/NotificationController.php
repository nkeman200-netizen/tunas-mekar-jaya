<?php

declare(strict_types=1);

namespace App\Controllers\Api\V1;

use App\Controllers\BaseController;
use App\Traits\ApiControllerSecurityTrait;
use App\Traits\ApiResponseTrait;
use CodeIgniter\HTTP\ResponseInterface;
use Config\Services;

final class NotificationController extends BaseController
{
    use ApiResponseTrait;
    use ApiControllerSecurityTrait;

    public function index(): ResponseInterface
    {
        $user   = $this->requireAuthenticatedUser();
        $query  = $this->request->getGet();
        $result = Services::notificationService()->listUserNotifications(
            $user->id,
            is_array($query) ? $query : [],
        );

        return $this->applyNoStoreHeaders(
            $this->respondPaginated(
                $result['items'],
                $result['page'],
                $result['per_page'],
                $result['total'],
                'Daftar notifikasi berhasil diambil.',
                ['self' => '/api/v1/notifications'],
            ),
        );
    }

    public function unreadCount(): ResponseInterface
    {
        $user  = $this->requireAuthenticatedUser();
        $count = Services::notificationService()->countUnread($user->id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                ['unread_count' => $count],
                'Jumlah notifikasi belum dibaca berhasil diambil.',
                200,
                ['self' => '/api/v1/notifications/unread-count'],
            ),
        );
    }

    public function markRead(int|string $id): ResponseInterface
    {
        $user           = $this->requireAuthenticatedUser();
        $notificationId = $this->parsePositiveId($id, 'Notifikasi');
        $result         = Services::notificationService()->markAsRead($user->id, $notificationId);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Notifikasi ditandai sudah dibaca.',
                200,
                ['self' => "/api/v1/notifications/{$notificationId}/read"],
            ),
        );
    }

    public function markAllRead(): ResponseInterface
    {
        $user   = $this->requireAuthenticatedUser();
        $result = Services::notificationService()->markAllAsRead($user->id);

        return $this->applyNoStoreHeaders(
            $this->respondSuccess(
                $result,
                'Semua notifikasi ditandai sudah dibaca.',
                200,
                ['self' => '/api/v1/notifications/read-all'],
            ),
        );
    }
}
