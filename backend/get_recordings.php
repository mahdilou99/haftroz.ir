<?php
header('Content-Type: application/json; charset=utf-8');
header('Access-Control-Allow-Origin: *');
header('Access-Control-Allow-Methods: GET, OPTIONS');
header('Access-Control-Allow-Headers: Content-Type');

if ($_SERVER['REQUEST_METHOD'] === 'OPTIONS') {
    exit(0);
}

require_once __DIR__ . '/config.php';

try {
    $pdo = new PDO("mysql:host=$db_host;dbname=$db_name;charset=utf8mb4", $db_user, $db_pass);
    $pdo->setAttribute(PDO::ATTR_ERRMODE, PDO::ERRMODE_EXCEPTION);

    // ایجاد جدول آرا در صورت نبودن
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

    $page = isset($_GET['page']) ? max(1, (int)$_GET['page']) : 1;
    $limit = isset($_GET['limit']) ? max(1, min(50, (int)$_GET['limit'])) : 12;
    $offset = ($page - 1) * $limit;
    $sort = (isset($_GET['sort']) && $_GET['sort'] === 'top') ? 'top' : 'latest';

    $countStmt = $pdo->query("SELECT COUNT(*) FROM recordings WHERE is_approved = 1");
    $total = (int)$countStmt->fetchColumn();
    $totalPages = (int)ceil($total / $limit);

    $orderBy = ($sort === 'top')
        ? "COALESCE(v.avg_rating, 0) DESC, COALESCE(v.votes_count, 0) DESC, r.id DESC"
        : "r.id DESC";

    $sql = "
        SELECT 
            r.id, 
            r.story_id, 
            COALESCE(u.name, 'کاربر مهمان') AS user_name, 
            COALESCE(s.title, CONCAT('قصه شماره ', r.story_id)) AS story_title, 
            r.file_path, 
            r.created_at,
            COALESCE(v.votes_count, 0) AS votes_count,
            COALESCE(v.avg_rating, 0) AS avg_rating
        FROM recordings r 
        LEFT JOIN users u ON r.user_id = u.id 
        LEFT JOIN stories s ON r.story_id = s.id 
        LEFT JOIN (
            SELECT recording_id, COUNT(*) AS votes_count, ROUND(AVG(rating), 1) AS avg_rating
            FROM recording_votes
            GROUP BY recording_id
        ) v ON r.id = v.recording_id
        WHERE r.is_approved = 1 
        ORDER BY {$orderBy}
        LIMIT :limit OFFSET :offset
    ";

    $stmt = $pdo->prepare($sql);
    $stmt->bindValue(':limit', $limit, PDO::PARAM_INT);
    $stmt->bindValue(':offset', $offset, PDO::PARAM_INT);
    $stmt->execute();
    $recordings = $stmt->fetchAll(PDO::FETCH_ASSOC);

    foreach ($recordings as &$rec) {
        $rec['id'] = (int)$rec['id'];
        $rec['votes_count'] = (int)$rec['votes_count'];
        $rec['avg_rating'] = (float)$rec['avg_rating'];
    }

    echo json_encode([
        'success' => true,
        'sort' => $sort,
        'data' => $recordings,
        'pagination' => [
            'current_page' => $page,
            'total_pages' => max(1, $totalPages),
            'total_items' => $total
        ]
    ], JSON_UNESCAPED_UNICODE);
} catch (PDOException $e) {
    http_response_code(500);
    echo json_encode(['success' => false, 'message' => 'Database error occurred.'], JSON_UNESCAPED_UNICODE);
}
?>
