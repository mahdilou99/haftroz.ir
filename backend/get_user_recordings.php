<?php
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit(0);
}

require_once __DIR__ . '/config.php';

$user_id = isset($_GET['user_id']) ? (int)$_GET['user_id'] : 0;

if ($user_id <= 0) {
    echo json_encode([
        'success' => true,
        'recorded_stories' => []
    ], JSON_UNESCAPED_UNICODE);
    exit;
}

try {
    $pdo = new PDO("mysql:host=$db_host;dbname=$db_name;charset=utf8mb4", $db_user, $db_pass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    $stmt = $pdo->prepare("SELECT DISTINCT story_id FROM recordings WHERE user_id = ?");
    $stmt->execute([$user_id]);
    $storyIds = $stmt->fetchAll(PDO::FETCH_COLUMN);

    $storyIds = array_map('intval', $storyIds);

    echo json_encode([
        'success' => true,
        'recorded_stories' => $storyIds
    ], JSON_UNESCAPED_UNICODE);

} catch (Exception $e) {
    http_response_code(500);
    echo json_encode([
        'success' => false,
        'recorded_stories' => [],
        'message' => 'خطا در دریافت لیست داستان‌های ضبط‌شده'
    ], JSON_UNESCAPED_UNICODE);
}
?>
