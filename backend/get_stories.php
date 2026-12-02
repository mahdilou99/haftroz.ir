<?php
if (!headers_sent() && extension_loaded('zlib') && isset($_SERVER['HTTP_ACCEPT_ENCODING']) && strpos($_SERVER['HTTP_ACCEPT_ENCODING'], 'gzip') !== false) {
    ob_start('ob_gzhandler');
}

header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');
header('Cache-Control: public, max-age=300');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit(0);
}

require_once __DIR__ . '/config.php';

try {
    $pdo = new PDO("mysql:host=$db_host;dbname=$db_name;charset=utf8mb4", $db_user, $db_pass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    // بررسی وجود ستون image_url برای سازگاری کامل با دیتابیس‌های قدیم و جدید
    $hasImageCol = false;
    try {
        $colCheck = $pdo->query("SHOW COLUMNS FROM stories LIKE 'image_url'");
        $hasImageCol = $colCheck && $colCheck->rowCount() > 0;
    } catch (Exception $e) {
        $hasImageCol = false;
    }
    $imageSelect = $hasImageCol ? ", image_url" : ", NULL AS image_url";

    // حالت ۱: دریافت متن کامل یک داستان خاص (?id=123)
    if (isset($_GET['id']) && is_numeric($_GET['id'])) {
        $storyId = (int)$_GET['id'];
        $stmt = $pdo->prepare("SELECT id, category_name, category_name AS categoryId, title, content_text, content_text AS content{$imageSelect} FROM stories WHERE id = ? LIMIT 1");
        $stmt->execute([$storyId]);
        $story = $stmt->fetch(PDO::FETCH_ASSOC);

        if ($story) {
            $story['id'] = (string)$story['id'];
            echo json_encode([
                'success' => true,
                'data' => $story
            ], JSON_UNESCAPED_UNICODE);
        } else {
            http_response_code(404);
            echo json_encode([
                'success' => false,
                'error' => 'داستان مورد نظر یافت نشد'
            ], JSON_UNESCAPED_UNICODE);
        }
        exit;
    }

    // حالت ۲: لیست سبک عناوین داستان‌ها بدون متن کامل (?mode=list) — حدود ۵۰۰ برابر سبک‌تر و سریع‌تر
    if (isset($_GET['mode']) && $_GET['mode'] === 'list') {
        $stmt = $pdo->query("SELECT id, category_name, category_name AS categoryId, title{$imageSelect} FROM stories ORDER BY order_index ASC, id DESC");
        $stories = $stmt->fetchAll(PDO::FETCH_ASSOC);

        foreach ($stories as &$story) {
            $story['id'] = (string)$story['id'];
        }

        echo json_encode([
            'success' => true,
            'mode' => 'list',
            'total' => count($stories),
            'data' => $stories
        ], JSON_UNESCAPED_UNICODE);
        exit;
    }

    // حالت ۳: سازگاری با نسخه‌های قدیمی اپلیکیشن (با فشرده‌سازی Gzip و UTF-8 واقعی)
    $stmt = $pdo->query("SELECT id, category_name, category_name AS categoryId, title, content_text, content_text AS content{$imageSelect} FROM stories ORDER BY order_index ASC, id DESC");
    $stories = $stmt->fetchAll(PDO::FETCH_ASSOC);

    foreach ($stories as &$story) {
        $story['id'] = (string)$story['id'];
    }

    echo json_encode([
        'success' => true,
        'data' => $stories
    ], JSON_UNESCAPED_UNICODE);

} catch (Exception $e) {
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'error' => 'خطا در ارتباط با سرور'
    ], JSON_UNESCAPED_UNICODE);
}
?>
