;; title: queuex-scheduler
;; version: 1.0.0
;; summary: Tokenized AI Compute Scheduler for managing shared GPU queues
;; description: A decentralized system for scheduling and managing GPU compute resources
;;              using tokenized access control and queue management

;; ===== CONSTANTS =====

(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-authorized (err u101))
(define-constant err-insufficient-tokens (err u102))
(define-constant err-invalid-job-id (err u103))
(define-constant err-job-already-exists (err u104))
(define-constant err-job-not-found (err u105))
(define-constant err-invalid-gpu-id (err u106))
(define-constant err-gpu-not-available (err u107))
(define-constant err-invalid-priority (err u108))
(define-constant err-job-already-completed (err u109))
(define-constant err-insufficient-balance (err u110))
(define-constant err-invalid-duration (err u111))
(define-constant err-gpu-already-registered (err u112))

(define-constant max-priority u10)
(define-constant min-job-duration u1)
(define-constant max-job-duration u1440) ;; 24 hours in minutes
(define-constant base-compute-cost u100) ;; Base cost per minute
(define-constant priority-multiplier u50) ;; Additional cost per priority level

;; ===== DATA VARIABLES =====

(define-data-var next-job-id uint u1)
(define-data-var next-gpu-id uint u1)
(define-data-var total-compute-tokens uint u0)
(define-data-var protocol-fees-collected uint u0)
(define-data-var jobs-processed uint u0)
(define-data-var total-compute-hours uint u0)

;; ===== DATA MAPS =====

;; User compute token balances
(define-map user-balances principal uint)

;; GPU resource registry
(define-map gpu-registry
  uint ;; gpu-id
  {
    owner: principal,
    compute-power: uint, ;; TFLOPS or similar metric
    hourly-rate: uint,
    status: (string-ascii 20), ;; "available", "busy", "maintenance"
    total-jobs-completed: uint,
    reputation-score: uint
  }
)

;; Compute job queue
(define-map job-queue
  uint ;; job-id
  {
    submitter: principal,
    gpu-id: (optional uint),
    job-type: (string-ascii 50),
    priority: uint,
    duration: uint, ;; in minutes
    cost: uint,
    status: (string-ascii 20), ;; "queued", "running", "completed", "failed"
    created-at: uint,
    started-at: (optional uint),
    completed-at: (optional uint),
    result-hash: (optional (string-ascii 64))
  }
)

;; Queue priority mapping for efficient sorting
(define-map priority-queue
  { priority: uint, job-id: uint }
  bool
)

;; User job history
(define-map user-jobs
  { user: principal, job-index: uint }
  uint ;; job-id
)

(define-map user-job-count principal uint)

;; GPU availability schedule
(define-map gpu-schedule
  { gpu-id: uint, time-slot: uint }
  (optional uint) ;; job-id if occupied
)

;; Staking rewards for GPU providers
(define-map gpu-earnings
  uint ;; gpu-id
  uint ;; total earnings
)

;; ===== PRIVATE FUNCTIONS =====

(define-private (calculate-job-cost (duration uint) (priority uint))
  (let (
    (base-cost (* duration base-compute-cost))
    (priority-fee (* priority priority-multiplier duration))
  )
    (+ base-cost priority-fee)
  )
)

(define-private (get-user-balance (user principal))
  (default-to u0 (map-get? user-balances user))
)

(define-private (set-user-balance (user principal) (amount uint))
  (map-set user-balances user amount)
)

(define-private (increment-job-count (user principal))
  (let (
    (current-count (default-to u0 (map-get? user-job-count user)))
  )
    (map-set user-job-count user (+ current-count u1))
    (map-set user-jobs { user: user, job-index: current-count } (var-get next-job-id))
  )
)

(define-private (find-available-gpu (required-compute uint))
  (let (
    (gpu-id u1) ;; Simplified: would iterate through GPUs in real implementation
  )
    (match (map-get? gpu-registry gpu-id)
      gpu-info
        (if (and 
              (>= (get compute-power gpu-info) required-compute)
              (is-eq (get status gpu-info) "available")
            )
          (some gpu-id)
          none
        )
      none
    )
  )
)

(define-private (update-gpu-status (gpu-id uint) (new-status (string-ascii 20)))
  (match (map-get? gpu-registry gpu-id)
    gpu-info
      (map-set gpu-registry gpu-id
        (merge gpu-info { status: new-status })
      )
    false
  )
)

(define-private (complete-job-internal (job-id uint) (result-hash (string-ascii 64)))
  (match (map-get? job-queue job-id)
    job-info
      (let (
        (updated-job (merge job-info {
          status: "completed",
          completed-at: (some stacks-block-height),
          result-hash: (some result-hash)
        }))
      )
        (map-set job-queue job-id updated-job)
        (match (get gpu-id job-info)
          gpu-id
            (begin
              (update-gpu-status gpu-id "available")
              (let (
                (current-earnings (default-to u0 (map-get? gpu-earnings gpu-id)))
                (job-payment (get cost job-info))
              )
                (map-set gpu-earnings gpu-id (+ current-earnings job-payment))
              )
            )
          true
        )
        (var-set jobs-processed (+ (var-get jobs-processed) u1))
        (var-set total-compute-hours (+ (var-get total-compute-hours) (get duration job-info)))
        true
      )
    false
  )
)

;; ===== PUBLIC FUNCTIONS =====

;; Initialize contract with owner tokens
(define-public (initialize (initial-tokens uint))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (var-set total-compute-tokens initial-tokens)
    (set-user-balance contract-owner initial-tokens)
    (ok true)
  )
)

;; Register a new GPU resource
(define-public (register-gpu (compute-power uint) (hourly-rate uint))
  (let (
    (gpu-id (var-get next-gpu-id))
  )
    (asserts! (is-none (map-get? gpu-registry gpu-id)) err-gpu-already-registered)
    (map-set gpu-registry gpu-id {
      owner: tx-sender,
      compute-power: compute-power,
      hourly-rate: hourly-rate,
      status: "available",
      total-jobs-completed: u0,
      reputation-score: u100
    })
    (var-set next-gpu-id (+ gpu-id u1))
    (ok gpu-id)
  )
)

;; Purchase compute tokens
(define-public (purchase-tokens (amount uint))
  (let (
    (current-balance (get-user-balance tx-sender))
    (new-balance (+ current-balance amount))
  )
    ;; In a real implementation, this would involve STX payment
    (set-user-balance tx-sender new-balance)
    (var-set total-compute-tokens (+ (var-get total-compute-tokens) amount))
    (ok new-balance)
  )
)

;; Submit a compute job to the queue
(define-public (submit-job (job-type (string-ascii 50)) (priority uint) (duration uint))
  (let (
    (job-id (var-get next-job-id))
    (job-cost (calculate-job-cost duration priority))
    (user-balance (get-user-balance tx-sender))
  )
    (asserts! (<= priority max-priority) err-invalid-priority)
    (asserts! (and (>= duration min-job-duration) (<= duration max-job-duration)) err-invalid-duration)
    (asserts! (>= user-balance job-cost) err-insufficient-balance)
    
    ;; Deduct cost from user balance
    (set-user-balance tx-sender (- user-balance job-cost))
    
    ;; Create job entry
    (map-set job-queue job-id {
      submitter: tx-sender,
      gpu-id: none,
      job-type: job-type,
      priority: priority,
      duration: duration,
      cost: job-cost,
      status: "queued",
      created-at: stacks-block-height,
      started-at: none,
      completed-at: none,
      result-hash: none
    })
    
    ;; Add to priority queue
    (map-set priority-queue { priority: priority, job-id: job-id } true)
    
    ;; Update user job tracking
    (increment-job-count tx-sender)
    
    ;; Increment job counter
    (var-set next-job-id (+ job-id u1))
    
    (ok job-id)
  )
)

;; Assign job to GPU (automated scheduling)
(define-public (assign-job (job-id uint) (gpu-id uint))
  (let (
    (job-info (unwrap! (map-get? job-queue job-id) err-job-not-found))
    (gpu-info (unwrap! (map-get? gpu-registry gpu-id) err-invalid-gpu-id))
  )
    (asserts! (is-eq (get status job-info) "queued") err-job-already-completed)
    (asserts! (is-eq (get status gpu-info) "available") err-gpu-not-available)
    
    ;; Update job with GPU assignment
    (map-set job-queue job-id
      (merge job-info {
        gpu-id: (some gpu-id),
        status: "running",
        started-at: (some stacks-block-height)
      })
    )
    
    ;; Mark GPU as busy
    (update-gpu-status gpu-id "busy")
    
    (ok true)
  )
)

;; Complete a job (called by GPU provider)
(define-public (complete-job (job-id uint) (result-hash (string-ascii 64)))
  (let (
    (job-info (unwrap! (map-get? job-queue job-id) err-job-not-found))
  )
    (match (get gpu-id job-info)
      assigned-gpu-id
        (let (
          (gpu-info (unwrap! (map-get? gpu-registry assigned-gpu-id) err-invalid-gpu-id))
        )
          (asserts! (is-eq tx-sender (get owner gpu-info)) err-not-authorized)
          (asserts! (is-eq (get status job-info) "running") err-job-already-completed)
          (complete-job-internal job-id result-hash)
          (ok true)
        )
      err-invalid-job-id
    )
  )
)

;; Cancel a queued job
(define-public (cancel-job (job-id uint))
  (let (
    (job-info (unwrap! (map-get? job-queue job-id) err-job-not-found))
  )
    (asserts! (is-eq tx-sender (get submitter job-info)) err-not-authorized)
    (asserts! (is-eq (get status job-info) "queued") err-job-already-completed)
    
    ;; Refund user
    (let (
      (refund-amount (get cost job-info))
      (current-balance (get-user-balance tx-sender))
    )
      (set-user-balance tx-sender (+ current-balance refund-amount))
    )
    
    ;; Update job status
    (map-set job-queue job-id
      (merge job-info { status: "cancelled" })
    )
    
    (ok true)
  )
)

;; Withdraw earnings (GPU providers)
(define-public (withdraw-earnings (gpu-id uint))
  (let (
    (gpu-info (unwrap! (map-get? gpu-registry gpu-id) err-invalid-gpu-id))
    (earnings (default-to u0 (map-get? gpu-earnings gpu-id)))
  )
    (asserts! (is-eq tx-sender (get owner gpu-info)) err-not-authorized)
    (asserts! (> earnings u0) err-insufficient-balance)
    
    ;; Reset earnings
    (map-set gpu-earnings gpu-id u0)
    
    ;; Add to user balance (simplified - would be STX transfer in real implementation)
    (let (
      (current-balance (get-user-balance tx-sender))
    )
      (set-user-balance tx-sender (+ current-balance earnings))
    )
    
    (ok earnings)
  )
)

;; ===== READ ONLY FUNCTIONS =====

(define-read-only (get-job-info (job-id uint))
  (map-get? job-queue job-id)
)

(define-read-only (get-gpu-info (gpu-id uint))
  (map-get? gpu-registry gpu-id)
)

(define-read-only (get-user-balance-read (user principal))
  (get-user-balance user)
)

(define-read-only (get-user-job-history (user principal) (start uint) (limit uint))
  (let (
    (job-count (default-to u0 (map-get? user-job-count user)))
  )
    (if (< start job-count)
      (some {
        total-jobs: job-count,
        jobs: (list)
      })
      none
    )
  )
)

(define-read-only (get-queue-stats)
  {
    total-jobs: (- (var-get next-job-id) u1),
    jobs-processed: (var-get jobs-processed),
    total-compute-tokens: (var-get total-compute-tokens),
    total-gpus: (- (var-get next-gpu-id) u1),
    total-compute-hours: (var-get total-compute-hours)
  }
)

(define-read-only (get-job-cost-estimate (duration uint) (priority uint))
  (if (and (<= priority max-priority) (and (>= duration min-job-duration) (<= duration max-job-duration)))
    (some (calculate-job-cost duration priority))
    none
  )
)

(define-read-only (get-gpu-earnings (gpu-id uint))
  (default-to u0 (map-get? gpu-earnings gpu-id))
)

