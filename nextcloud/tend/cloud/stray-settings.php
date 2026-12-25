<?php
// Made by tend. Prints the settings in config.php that should not be there: those that
// neither Nextcloud itself nor tend.config.php has, and lists with more in them than
// tend.config.php says, since Nextcloud merges the two.
$own = [
    'instanceid', 'passwordsalt', 'secret', 'version', 'installed', 'maintenance', 'data-fingerprint',
    'dbtype', 'dbname', 'dbhost', 'dbport', 'dbtableprefix', 'dbuser', 'dbpassword',
];

$load = function (string $file): array {
    $CONFIG = [];
    if (is_file($file)) {
        include $file;
    }
    return $CONFIG;
};
$has = $load('/etc/nextcloud/config.php');
$wants = $load('/etc/nextcloud/tend.config.php');
$merged = array_replace_recursive($has, $wants);

foreach (array_keys($has) as $key) {
    if (array_key_exists($key, $wants) ? $merged[$key] !== $wants[$key] : !in_array($key, $own, true)) {
        echo $key, "\n";
    }
}
