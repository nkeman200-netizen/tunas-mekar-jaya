<?php

declare(strict_types=1);

namespace App\Database\Seeds;

use App\Models\StoreSettingModel;
use CodeIgniter\Database\Seeder;

final class StoreSettingSeeder extends Seeder
{
    public function run(): void
    {
        $model    = new StoreSettingModel($this->db);
        $existing = $model->find(1);

        if ($existing !== null) {
            return;
        }

        $model->insert([
            'id'                       => 1,
            'store_name'               => 'Tunas Mekar Jaya',
            'origin_province_id'       => null,
            'origin_city_id'           => null,
            'origin_subdistrict_id'    => null,
            'origin_label'             => null,
            'protective_packaging_fee' => 10000,
            'whatsapp_number'          => '6281200000000',
            'store_address'            => 'Cilacap, Jawa Tengah',
        ]);
    }
}
