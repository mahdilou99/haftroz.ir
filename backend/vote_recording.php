<?php
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: POST, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit(0);
}

if ($_SERVER['REQUEST_METHOD'] !== 'POST') {
    http_response_code(405);
    echo json_encode(['success' => false, 'message' => 'فقط درخواست POST مجاز است.'], JSON_UNESCAPED_UNICODE);
    exit;
}

require_once __DIR__ . '/config.php';

$raw = file_get_contents('php://input');
$data = json_decode($raw, true);
if (!is_array($data)) {
    $data = $_POST;
}

$recording_id = isset($data['recording_id']) ? (int)$data['recording_id'] : 0;
$rating = isset($data['rating']) ? (int)$data['rating'] : 0;
$voter_token = isset($data['voter_token']) ? trim((string)$data['voter_token']) : '';

if ($recording_id <= 0 || $rating < 1 || $rating > 5) {
    http_response_code(400);
    echo json_encode(['success' => false, 'message' => 'شناسه فایل یا امتیاز (۱ تا ۵) نامعتبر است.'], JSON_UNESCAPED_UNICODE);
    exit;
}

$ip = $_SERVER['HTTP_CF_CONNECTING_IP'] ?? $_SERVER['HTTP_X_FORWARDED_FOR'] ?? $_SERVER['REMOTE_ADDR'] ?? 'unknown';
if (strpos($ip, ',') !== false) {
    $ip = trim(explode(',', $ip)[0]);
}
$voter_hash = hash('sha256', ($voter_token !== '' ? $voter_token : 'anon') . '|' . $ip);

try {
    $pdo = new PDO("mysql:host=$db_host;dbname=$db_name;charset=utf8mb4", $db_user, $db_pass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    $pdo->exec("CREATE TABLE IF NOT EXISTS `recording_votes` (
        `id` BIGINT AUTO_INCREMENT PRIMARY KEY,
        `recording_id` INT NOT NULL,
        `voter_hash` VARCHAR(64) NOT NULL,
        `rating` TINYINT NOT NULL DEFAULT 5,
        `created_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP,
        `updated_at` TIMESTAMP DEFAULT CURRENT_TIMESTAMP ON UPDATE CURRENT_TIMESTAMP,
        UNIQUE KEY `uniq_vote` (`recording_id`, `voter_hash`),
        INDEX (`recording_id`)
    ) ENGINE=InnoDB DEFAULT CHARSET=utf8mb4 COLLATE=utf8mb4_unicode_ci;");

    // بررسی وجود فایل صوتی تاییدشده
    $check = $pdo->prepare("SELECT id FROM recordings WHERE id = ? AND is_approved = 1 LIMIT 1");
    $check->execute([$recording_id]);
    if (!$check->fetch()) {
        http_response_code(404);
        echo json_encode(['success' => false, 'message' => 'فایل صوتی مورد نظر یافت نشد.'], JSON_UNESCAPED_UNICODE);
        exit;
    }

    // ثبت یا به‌روزرسانی رای کاربر (بدون امکان تکرار تقلبی)
    $stmt = $pdo->prepare("
        INSERT INTO recording_votes (recording_id, voter_hash, rating)
        VALUES (?, ?, ?)
        ON DUPLICATE KEY UPDATE rating = VALUES(rating), updated_at = NOW()
    ");
    $stmt->execute([$recording_id, $voter_hash, $rating]);

    // محاسبه میانگین و تعداد کل آرا
    $agg = $pdo->prepare("
        SELECT COUNT(*) AS votes_count, COALESCE(ROUND(AVG(rating), 1), 0) AS avg_rating
        FROM recording_votes
        WHERE recording_id = ?
    ");
    $agg->execute([$recording_id]);
    $stats = $agg->fetch(PDO::FETCH_ASSOC);

    echo json_encode([
        'success' => true,
        'recording_id' => $recording_id,
        'user_rating' => $rating,
        'votes_count' => (int)$stats['votes_count'],
        'avg_rating' => (float)$stats['avg_rating'],
        'message' => 'رای شما با موفقیت ثبت شد.'
    ], JSON_UNESCAPED_UNICODE);

} catch (Exception $e) {
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'خطا در ثبت رای. لطفاً دوباره تلاش کنید.'], JSON_UNESCAPED_UNICODE);
}
?>
