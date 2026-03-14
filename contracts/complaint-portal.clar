;; CivicBox - Blockchain Public Complaint Portal
;; An immutable feedback system for public complaints and transparency

;; Constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-INVALID-STATUS (err u400))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-CATEGORY (err u422))
(define-constant ERR-EMPTY-DESCRIPTION (err u406))
(define-constant ERR-INVALID-PRIORITY (err u407))
(define-constant ERR-COMPLAINT-CLOSED (err u410))

;; Status constants
(define-constant STATUS-OPEN u1)
(define-constant STATUS-IN-PROGRESS u2)
(define-constant STATUS-RESOLVED u3)
(define-constant STATUS-CLOSED u4)

;; Priority constants
(define-constant PRIORITY-LOW u1)
(define-constant PRIORITY-MEDIUM u2)
(define-constant PRIORITY-HIGH u3)
(define-constant PRIORITY-CRITICAL u4)

;; Category constants
(define-constant CATEGORY-INFRASTRUCTURE u1)
(define-constant CATEGORY-PUBLIC-SERVICES u2)
(define-constant CATEGORY-SAFETY u3)
(define-constant CATEGORY-ENVIRONMENT u4)
(define-constant CATEGORY-GOVERNANCE u5)
(define-constant CATEGORY-OTHER u6)

;; Data Variables
(define-data-var complaint-counter uint u0)
(define-data-var total-complaints uint u0)
(define-data-var resolved-complaints uint u0)
(define-data-var contract-paused bool false)

;; Data Maps
(define-map complaints
  uint
  {
    id: uint,
    complainant: principal,
    title: (string-ascii 200),
    description: (string-utf8 1000),
    category: uint,
    priority: uint,
    status: uint,
    created-at: uint,
    updated-at: uint,
    assigned-to: (optional principal),
    location: (optional (string-ascii 200)),
    public-visible: bool
  }
)

(define-map complaint-responses
  { complaint-id: uint, response-id: uint }
  {
    responder: principal,
    message: (string-utf8 500),
    timestamp: uint,
    is-official: bool
  }
)

(define-map response-counter
  uint
  uint
)

(define-map user-complaints
  principal
  (list 100 uint)
)

(define-map category-stats
  uint
  { total: uint, resolved: uint }
)

(define-map authorized-responders
  principal
  bool
)

(define-map complaint-votes
  { complaint-id: uint, voter: principal }
  { vote-type: bool, timestamp: uint }
)

(define-map complaint-vote-counts
  uint
  { upvotes: uint, downvotes: uint }
)

;; Private Functions
(define-private (is-valid-category (category uint))
  (and (>= category CATEGORY-INFRASTRUCTURE)
       (<= category CATEGORY-OTHER))
)

(define-private (is-valid-priority (priority uint))
  (and (>= priority PRIORITY-LOW)
       (<= priority PRIORITY-CRITICAL))
)

(define-private (is-valid-status (status uint))
  (and (>= status STATUS-OPEN)
       (<= status STATUS-CLOSED))
)

(define-private (is-authorized-responder (user principal))
  (or (is-eq user CONTRACT-OWNER)
      (default-to false (map-get? authorized-responders user))
  )
)

(define-private (increment-category-stat (category uint))
  (let (
    (current-stats (default-to { total: u0, resolved: u0 } 
                                (map-get? category-stats category)))
  )
    (map-set category-stats category
      { total: (+ (get total current-stats) u1),
        resolved: (get resolved current-stats) }
    )
  )
)

(define-private (increment-resolved-category-stat (category uint))
  (let (
    (current-stats (default-to { total: u0, resolved: u0 }
                                (map-get? category-stats category)))
  )
    (map-set category-stats category
      { total: (get total current-stats),
        resolved: (+ (get resolved current-stats) u1) }
    )
  )
)

(define-private (add-complaint-to-user (user principal) (complaint-id uint))
  (let (
    (current-list (default-to (list) (map-get? user-complaints user)))
    (new-list (as-max-len? (append current-list complaint-id) u100))
  )
    (match new-list
      success (begin
        (map-set user-complaints user success)
        true
      )
      false
    )
  )
)

;; Public Functions

;; Submit a new complaint
(define-public (submit-complaint 
                (title (string-ascii 200))
                (description (string-utf8 1000))
                (category uint)
                (priority uint)
                (location (optional (string-ascii 200)))
                (public-visible bool))
  (let (
    (complaint-id (+ (var-get complaint-counter) u1))
  )
    (asserts! (not (var-get contract-paused)) ERR-UNAUTHORIZED)
    (asserts! (is-valid-category category) ERR-INVALID-CATEGORY)
    (asserts! (is-valid-priority priority) ERR-INVALID-PRIORITY)
    (asserts! (> (len description) u0) ERR-EMPTY-DESCRIPTION)
    
    (map-set complaints complaint-id
      {
        id: complaint-id,
        complainant: tx-sender,
        title: title,
        description: description,
        category: category,
        priority: priority,
        status: STATUS-OPEN,
        created-at: stacks-block-height,
        updated-at: stacks-block-height,
        assigned-to: none,
        location: location,
        public-visible: public-visible
      }
    )
    
    (var-set complaint-counter complaint-id)
    (var-set total-complaints (+ (var-get total-complaints) u1))
    
    (increment-category-stat category)
    (add-complaint-to-user tx-sender complaint-id)
    
    ;; Initialize vote counts
    (map-set complaint-vote-counts complaint-id
      { upvotes: u0, downvotes: u0 }
    )
    
    (ok complaint-id)
  )
)

;; Update complaint status (authorized responders only)
(define-public (update-complaint-status (complaint-id uint) (new-status uint))
  (let (
    (complaint (unwrap! (map-get? complaints complaint-id) ERR-NOT-FOUND))
  )
    (asserts! (is-authorized-responder tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-valid-status new-status) ERR-INVALID-STATUS)
    (asserts! (not (is-eq (get status complaint) STATUS-CLOSED)) ERR-COMPLAINT-CLOSED)
    
    (map-set complaints complaint-id
      (merge complaint {
        status: new-status,
        updated-at: stacks-block-height
      })
    )
    
    ;; Update resolved counter if status changed to resolved
    (if (is-eq new-status STATUS-RESOLVED)
      (begin
        (var-set resolved-complaints (+ (var-get resolved-complaints) u1))
        (increment-resolved-category-stat (get category complaint))
      )
      true
    )
    
    (ok true)
  )
)

;; Assign complaint to a responder
(define-public (assign-complaint (complaint-id uint) (assignee principal))
  (let (
    (complaint (unwrap! (map-get? complaints complaint-id) ERR-NOT-FOUND))
  )
    (asserts! (is-authorized-responder tx-sender) ERR-UNAUTHORIZED)
    (asserts! (not (is-eq (get status complaint) STATUS-CLOSED)) ERR-COMPLAINT-CLOSED)
    
    (map-set complaints complaint-id
      (merge complaint {
        assigned-to: (some assignee),
        status: STATUS-IN-PROGRESS,
        updated-at: stacks-block-height
      })
    )
    
    (ok true)
  )
)

;; Add response to a complaint
(define-public (add-response (complaint-id uint) (message (string-utf8 500)))
  (let (
    (complaint (unwrap! (map-get? complaints complaint-id) ERR-NOT-FOUND))
    (current-response-count (default-to u0 (map-get? response-counter complaint-id)))
    (response-id (+ current-response-count u1))
    (is-official-responder (is-authorized-responder tx-sender))
  )
    (asserts! (not (is-eq (get status complaint) STATUS-CLOSED)) ERR-COMPLAINT-CLOSED)
    (asserts! (> (len message) u0) ERR-EMPTY-DESCRIPTION)
    
    (map-set complaint-responses
      { complaint-id: complaint-id, response-id: response-id }
      {
        responder: tx-sender,
        message: message,
        timestamp: stacks-block-height,
        is-official: is-official-responder
      }
    )
    
    (map-set response-counter complaint-id response-id)
    
    ;; Update complaint timestamp
    (map-set complaints complaint-id
      (merge complaint { updated-at: stacks-block-height })
    )
    
    (ok response-id)
  )
)

;; Vote on a complaint (upvote/downvote)
(define-public (vote-complaint (complaint-id uint) (vote-type bool))
  (let (
    (complaint (unwrap! (map-get? complaints complaint-id) ERR-NOT-FOUND))
    (vote-counts (default-to { upvotes: u0, downvotes: u0 }
                             (map-get? complaint-vote-counts complaint-id)))
    (existing-vote (map-get? complaint-votes { complaint-id: complaint-id, voter: tx-sender }))
  )
    (asserts! (get public-visible complaint) ERR-UNAUTHORIZED)
    
    ;; Remove existing vote if present
    (match existing-vote
      prev-vote
      (if (get vote-type prev-vote)
        (map-set complaint-vote-counts complaint-id
          { upvotes: (- (get upvotes vote-counts) u1),
            downvotes: (get downvotes vote-counts) })
        (map-set complaint-vote-counts complaint-id
          { upvotes: (get upvotes vote-counts),
            downvotes: (- (get downvotes vote-counts) u1) })
      )
      true
    )
    
    ;; Add new vote
    (map-set complaint-votes
      { complaint-id: complaint-id, voter: tx-sender }
      { vote-type: vote-type, timestamp: stacks-block-height }
    )
    
    ;; Update vote counts
    (let (
      (updated-counts (default-to { upvotes: u0, downvotes: u0 }
                                  (map-get? complaint-vote-counts complaint-id)))
    )
      (if vote-type
        (map-set complaint-vote-counts complaint-id
          { upvotes: (+ (get upvotes updated-counts) u1),
            downvotes: (get downvotes updated-counts) })
        (map-set complaint-vote-counts complaint-id
          { upvotes: (get upvotes updated-counts),
            downvotes: (+ (get downvotes updated-counts) u1) })
      )
    )
    
    (ok true)
  )
)

;; Admin function to authorize responders
(define-public (authorize-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-responders responder true)
    (ok true)
  )
)

;; Admin function to revoke responder authorization
(define-public (revoke-responder (responder principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-responders responder false)
    (ok true)
  )
)

;; Admin function to pause/unpause contract
(define-public (toggle-contract-pause)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (var-set contract-paused (not (var-get contract-paused)))
    (ok (var-get contract-paused))
  )
)

;; Read-only functions

;; Get complaint by ID
(define-read-only (get-complaint (complaint-id uint))
  (map-get? complaints complaint-id)
)

;; Get response by complaint ID and response ID
(define-read-only (get-response (complaint-id uint) (response-id uint))
  (map-get? complaint-responses { complaint-id: complaint-id, response-id: response-id })
)

;; Get total number of responses for a complaint
(define-read-only (get-response-count (complaint-id uint))
  (default-to u0 (map-get? response-counter complaint-id))
)

;; Get user's complaints
(define-read-only (get-user-complaints (user principal))
  (default-to (list) (map-get? user-complaints user))
)

;; Get category statistics
(define-read-only (get-category-stats (category uint))
  (map-get? category-stats category)
)

;; Get complaint vote counts
(define-read-only (get-vote-counts (complaint-id uint))
  (map-get? complaint-vote-counts complaint-id)
)

;; Get user's vote on a complaint
(define-read-only (get-user-vote (complaint-id uint) (voter principal))
  (map-get? complaint-votes { complaint-id: complaint-id, voter: voter })
)

;; Get contract statistics
(define-read-only (get-contract-stats)
  {
    total-complaints: (var-get total-complaints),
    resolved-complaints: (var-get resolved-complaints),
    pending-complaints: (- (var-get total-complaints) (var-get resolved-complaints)),
    contract-paused: (var-get contract-paused)
  }
)

;; Check if user is authorized responder
(define-read-only (is-responder-authorized (user principal))
  (is-authorized-responder user)
)

;; Get current complaint counter
(define-read-only (get-complaint-counter)
  (var-get complaint-counter)
)

