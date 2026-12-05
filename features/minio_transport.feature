Feature: S3-compatible endpoint
  In order to put my backup files into any S3-compatible storage
  As a backup operator
  I want to use the S3 transport with a custom endpoint (MinIO)

  Scenario: Move a file to a MinIO bucket
    Given a local file
    When I tell the sheep to work on job "minio-move-local-to-remote"
    Then the MinIO bucket should contain "move-job/dummy-\d{8}-\d{6}\.file" of 102400 bytes
    And the local file should have been removed

  Scenario: Copy a file to a MinIO bucket
    Given a local file
    When I tell the sheep to work on job "minio-copy-local-to-remote"
    Then the MinIO bucket should contain "copy-job/dummy-\d{8}-\d{6}\.file" of 102400 bytes
    And the local file should still exist

  Scenario: Copy a large file to a MinIO bucket using multipart upload
    Given a local file named "large.file" of 12582912 bytes
    When I tell the sheep to work on job "minio-copy-large-file"
    Then the MinIO bucket should contain "large-job/large-\d{8}-\d{6}\.file" of 12582912 bytes

  Scenario: Copy an object from a MinIO bucket to the localhost
    Given the MinIO bucket contains the object "download-job/dummy.file"
    When I tell the sheep to work on job "minio-copy-remote-to-local"
    Then the MinIO object should have been downloaded to the localhost
    And the MinIO object "download-job/dummy.file" should still exist

  Scenario: Keep the last backups on a MinIO bucket
    Given a local file
    And the MinIO bucket contains old backups of the file under "retention-job"
    When I tell the sheep to work on job "minio-retention"
    Then the MinIO "retention-job" listing should only contain the 2 newest backups and the unrelated keys
