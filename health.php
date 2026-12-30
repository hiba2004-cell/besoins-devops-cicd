<?php
require_once __DIR__ . '/config/database.php';
getConnection()->query('SELECT 1');
header('Content-Type: application/json');
echo json_encode(['status' => 'ok']);
