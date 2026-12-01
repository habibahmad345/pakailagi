<?php

namespace App\Console\Commands;

use App\Models\Item;
use App\Models\ItemImage;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;

class AttachPhotos extends Command
{
    protected $signature = 'items:attach-photos {folder} {--clear : Hapus semua foto barang yang ada sebelum memasang}';

    protected $description = 'Pasang foto ke barang berdasarkan nama file (kata kunci judul atau id barang)';

    public function handle()
    {
        $folder = rtrim($this->argument('folder'), '\\/');

        if (!is_dir($folder)) {
            $this->error("Folder tidak ditemukan: $folder");
            return self::FAILURE;
        }

        if ($this->option('clear')) {
            foreach (ItemImage::all() as $img) {
                Storage::disk('public')->delete($img->image_url);
            }
            ItemImage::query()->delete();
            $this->warn('Semua foto lama sudah dihapus.');
        }

        $files = array_values(array_filter(
            scandir($folder),
            fn ($f) => preg_match('/\.(jpe?g|png|webp)$/i', $f)
        ));

        if (count($files) === 0) {
            $this->error('Tidak ada file JPG/PNG/WEBP di folder itu.');
            return self::FAILURE;
        }

        $attached = 0;

        foreach ($files as $file) {
            $base = pathinfo($file, PATHINFO_FILENAME);
            $ext  = strtolower(pathinfo($file, PATHINFO_EXTENSION));

            // "jeans-2" -> kata kunci "jeans"; "meja-belajar" -> "meja belajar"
            $keyword = trim(str_replace(['-', '_'], ' ', preg_replace('/[-_ ]\d+$/', '', $base)));

            if (ctype_digit($base)) {
                // Nama file berupa angka = id barang, misalnya 5.jpg
                $items = Item::where('id', (int) $base)->get();
            } else {
                $items = Item::where('title', 'like', "%{$keyword}%")->get();
            }

            if ($items->isEmpty()) {
                $this->warn("Lewati {$file}: tidak ada barang yang cocok dengan \"{$keyword}\".");
                continue;
            }

            foreach ($items as $item) {
                $path = 'items/' . Str::random(40) . '.' . $ext;
                Storage::disk('public')->put(
                    $path,
                    file_get_contents($folder . DIRECTORY_SEPARATOR . $file)
                );

                ItemImage::create([
                    'item_id'    => $item->id,
                    'image_url'  => $path,
                    'sort_order' => $item->images()->count(),
                ]);

                $attached++;
                $this->line("{$file}  ->  [{$item->id}] {$item->title}");
            }
        }

        $this->info("Selesai: {$attached} foto dipasang.");
        return self::SUCCESS;
    }
}