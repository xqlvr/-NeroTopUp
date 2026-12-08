<?php

namespace App\Console\Commands;

use App\Services\CatalogImporter;
use Illuminate\Console\Command;

class CatalogImport extends Command
{
    protected $signature = 'catalog:import {--file= : Path catalog.json (default ../assets/catalog.json)}
                            {--update-meta : Perbarui metadata game (tidak menyentuh SKU, harga, status, gambar)}';
    protected $description = 'Impor katalog game dari catalog.json (idempoten)';

    public function handle(CatalogImporter $importer): int
    {
        $file = $this->option('file') ?: base_path('../assets/catalog.json');
        if (! is_file($file)) {
            $this->error("File tidak ditemukan: $file");

            return self::FAILURE;
        }
        $data = json_decode(file_get_contents($file), true, 512, JSON_THROW_ON_ERROR);
        $stats = $importer->import($data, (bool) $this->option('update-meta'));
        $this->table(array_keys($stats), [array_values($stats)]);

        return self::SUCCESS;
    }
}
