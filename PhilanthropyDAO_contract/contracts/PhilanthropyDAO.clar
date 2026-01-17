;; title: PhilanthropyDAO
;; version: 1.0.0
;; summary: Philanthropic governance contract for charitable fund allocation
;; description: Donor-weighted voting and impact measurement oracles for transparent giving

;; ============================================
;; CONSTANTS
;; ============================================

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u100))
(define-constant ERR-ALREADY-DONOR (err u101))
(define-constant ERR-NOT-DONOR (err u102))
(define-constant ERR-INVALID-AMOUNT (err u103))
(define-constant ERR-PROJECT-NOT-FOUND (err u104))
(define-constant ERR-PROJECT-NOT-ACTIVE (err u105))
(define-constant ERR-ALREADY-VOTED (err u106))
(define-constant ERR-VOTING-CLOSED (err u107))
(define-constant ERR-INSUFFICIENT-FUNDS (err u108))
(define-constant ERR-INVALID-ORACLE (err u109))
(define-constant ERR-PROJECT-NOT-FUNDED (err u110))
(define-constant ERR-IMPACT-ALREADY-RECORDED (err u111))
(define-constant ERR-WITHDRAWAL-FAILED (err u112))
(define-constant ERR-VOTING-ACTIVE (err u113))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Voting duration in blocks (~1 week at 10 min/block)
(define-constant VOTING-DURATION u1008)

;; Minimum donation amount (in microSTX)
(define-constant MIN-DONATION u1000000) ;; 1 STX

;; Quorum percentage (30%)
(define-constant QUORUM-PERCENTAGE u30)

;; ============================================
;; DATA VARIABLES
;; ============================================

;; Total funds in the DAO treasury
(define-data-var treasury-balance uint u0)

;; Project counter for unique IDs
(define-data-var project-counter uint u0)

;; Total donation weight (sum of all donor contributions)
(define-data-var total-donation-weight uint u0)

;; Registered impact oracle
(define-data-var impact-oracle (optional principal) none)

;; ============================================
;; DATA MAPS
;; ============================================

;; Donor information
(define-map donors
  principal
  {
    total-donated: uint,
    voting-weight: uint,
    joined-at: uint
  }
)

;; Charitable projects
(define-map projects
  uint
  {
    name: (string-ascii 64),
    description: (string-ascii 256),
    beneficiary: principal,
    funding-goal: uint,
    current-funding: uint,
    creator: principal,
    created-at: uint,
    voting-ends-at: uint,
    votes-for: uint,
    votes-against: uint,
    status: (string-ascii 16),
    impact-score: uint,
    impact-recorded: bool
  }
)

;; Track donor votes on projects
(define-map donor-votes
  { donor: principal, project-id: uint }
  { vote: bool, weight: uint }
)

;; ============================================
;; PRIVATE FUNCTIONS
;; ============================================

;; Calculate voting weight based on donation amount
;; Uses square root for more equitable voting (quadratic funding inspired)
(define-private (calculate-voting-weight (amount uint))
  (sqrti amount)
)

;; Check if caller is the contract owner
(define-private (is-owner)
  (is-eq tx-sender CONTRACT-OWNER)
)

;; Check if caller is a registered donor
(define-private (is-donor (caller principal))
  (is-some (map-get? donors caller))
)

;; Check if caller is the impact oracle
(define-private (is-impact-oracle)
  (match (var-get impact-oracle)
    oracle (is-eq tx-sender oracle)
    false
  )
)

;; Get donor voting weight
(define-private (get-donor-weight (donor principal))
  (default-to u0
    (get voting-weight (map-get? donors donor))
  )
)

;; ============================================
;; PUBLIC FUNCTIONS
;; ============================================

;; Donate to the DAO treasury and become a donor
(define-public (donate (amount uint))
  (begin
    ;; Validate amount
    (asserts! (>= amount MIN-DONATION) ERR-INVALID-AMOUNT)

    ;; Transfer STX to contract
    (try! (stx-transfer? amount tx-sender (as-contract tx-sender)))

    ;; Calculate new voting weight
    (let (
      (new-weight (calculate-voting-weight amount))
      (existing-donor (map-get? donors tx-sender))
    )
      ;; Update or create donor record
      (match existing-donor
        donor-data
        ;; Existing donor - update records
        (begin
          (map-set donors tx-sender {
            total-donated: (+ (get total-donated donor-data) amount),
            voting-weight: (+ (get voting-weight donor-data) new-weight),
            joined-at: (get joined-at donor-data)
          })
          (var-set total-donation-weight (+ (var-get total-donation-weight) new-weight))
        )
        ;; New donor - create record
        (begin
          (map-set donors tx-sender {
            total-donated: amount,
            voting-weight: new-weight,
            joined-at: stacks-block-height
          })
          (var-set total-donation-weight (+ (var-get total-donation-weight) new-weight))
        )
      )

      ;; Update treasury balance
      (var-set treasury-balance (+ (var-get treasury-balance) amount))

      (ok { donated: amount, weight: new-weight })
    )
  )
)

;; Create a new charitable project proposal
(define-public (create-project
  (name (string-ascii 64))
  (description (string-ascii 256))
  (beneficiary principal)
  (funding-goal uint))
  (let (
    (project-id (var-get project-counter))
    (voting-end (+ stacks-block-height VOTING-DURATION))
  )
    ;; Only donors can create projects
    (asserts! (is-donor tx-sender) ERR-NOT-DONOR)

    ;; Validate funding goal
    (asserts! (> funding-goal u0) ERR-INVALID-AMOUNT)

    ;; Create the project
    (map-set projects project-id {
      name: name,
      description: description,
      beneficiary: beneficiary,
      funding-goal: funding-goal,
      current-funding: u0,
      creator: tx-sender,
      created-at: stacks-block-height,
      voting-ends-at: voting-end,
      votes-for: u0,
      votes-against: u0,
      status: "voting",
      impact-score: u0,
      impact-recorded: false
    })

    ;; Increment project counter
    (var-set project-counter (+ project-id u1))

    (ok project-id)
  )
)

;; Vote on a project (donor-weighted voting)
(define-public (vote (project-id uint) (support bool))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (donor-data (unwrap! (map-get? donors tx-sender) ERR-NOT-DONOR))
    (weight (get voting-weight donor-data))
  )
    ;; Check project is in voting status
    (asserts! (is-eq (get status project) "voting") ERR-PROJECT-NOT-ACTIVE)

    ;; Check voting period hasn't ended
    (asserts! (<= stacks-block-height (get voting-ends-at project)) ERR-VOTING-CLOSED)

    ;; Check donor hasn't already voted
    (asserts! (is-none (map-get? donor-votes { donor: tx-sender, project-id: project-id })) ERR-ALREADY-VOTED)

    ;; Record the vote
    (map-set donor-votes
      { donor: tx-sender, project-id: project-id }
      { vote: support, weight: weight }
    )

    ;; Update project vote counts
    (if support
      (map-set projects project-id (merge project { votes-for: (+ (get votes-for project) weight) }))
      (map-set projects project-id (merge project { votes-against: (+ (get votes-against project) weight) }))
    )

    (ok { project-id: project-id, weight: weight, support: support })
  )
)

;; Finalize voting and determine project status
(define-public (finalize-voting (project-id uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (total-votes (+ (get votes-for project) (get votes-against project)))
    (total-weight (var-get total-donation-weight))
    (quorum-threshold (/ (* total-weight QUORUM-PERCENTAGE) u100))
  )
    ;; Check project is in voting status
    (asserts! (is-eq (get status project) "voting") ERR-PROJECT-NOT-ACTIVE)

    ;; Check voting period has ended
    (asserts! (> stacks-block-height (get voting-ends-at project)) ERR-VOTING-ACTIVE)

    ;; Determine outcome
    (if (and
          (>= total-votes quorum-threshold)
          (> (get votes-for project) (get votes-against project)))
      ;; Project approved
      (map-set projects project-id (merge project { status: "approved" }))
      ;; Project rejected
      (map-set projects project-id (merge project { status: "rejected" }))
    )

    (ok (get status (unwrap-panic (map-get? projects project-id))))
  )
)

;; Fund an approved project from treasury
(define-public (fund-project (project-id uint) (amount uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
    (current-treasury (var-get treasury-balance))
  )
    ;; Only owner can trigger funding
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)

    ;; Check project is approved
    (asserts! (is-eq (get status project) "approved") ERR-PROJECT-NOT-ACTIVE)

    ;; Check sufficient treasury balance
    (asserts! (>= current-treasury amount) ERR-INSUFFICIENT-FUNDS)

    ;; Check funding doesn't exceed goal
    (let (
      (new-funding (+ (get current-funding project) amount))
      (goal (get funding-goal project))
      (actual-amount (if (> new-funding goal) (- goal (get current-funding project)) amount))
    )
      ;; Transfer funds to beneficiary
      (try! (as-contract (stx-transfer? actual-amount tx-sender (get beneficiary project))))

      ;; Update project funding
      (map-set projects project-id (merge project {
        current-funding: (+ (get current-funding project) actual-amount),
        status: (if (>= (+ (get current-funding project) actual-amount) goal) "funded" "approved")
      }))

      ;; Update treasury balance
      (var-set treasury-balance (- current-treasury actual-amount))

      (ok { funded: actual-amount, remaining-goal: (- goal (+ (get current-funding project) actual-amount)) })
    )
  )
)

;; Set the impact measurement oracle (owner only)
(define-public (set-impact-oracle (oracle principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (var-set impact-oracle (some oracle))
    (ok oracle)
  )
)

;; Record impact score for a funded project (oracle only)
(define-public (record-impact (project-id uint) (score uint))
  (let (
    (project (unwrap! (map-get? projects project-id) ERR-PROJECT-NOT-FOUND))
  )
    ;; Only impact oracle can record
    (asserts! (is-impact-oracle) ERR-INVALID-ORACLE)

    ;; Project must be funded
    (asserts! (is-eq (get status project) "funded") ERR-PROJECT-NOT-FUNDED)

    ;; Impact not already recorded
    (asserts! (not (get impact-recorded project)) ERR-IMPACT-ALREADY-RECORDED)

    ;; Record the impact score (0-100 scale)
    (map-set projects project-id (merge project {
      impact-score: (if (> score u100) u100 score),
      impact-recorded: true,
      status: "completed"
    }))

    (ok { project-id: project-id, impact-score: score })
  )
)

;; Emergency withdrawal (owner only, for contract migration)
(define-public (emergency-withdraw (amount uint) (recipient principal))
  (begin
    (asserts! (is-owner) ERR-NOT-AUTHORIZED)
    (asserts! (<= amount (var-get treasury-balance)) ERR-INSUFFICIENT-FUNDS)

    (try! (as-contract (stx-transfer? amount tx-sender recipient)))
    (var-set treasury-balance (- (var-get treasury-balance) amount))

    (ok amount)
  )
)

;; ============================================
;; READ-ONLY FUNCTIONS
;; ============================================

;; Get donor information
(define-read-only (get-donor (donor principal))
  (map-get? donors donor)
)

;; Get project information
(define-read-only (get-project (project-id uint))
  (map-get? projects project-id)
)

;; Get donor's vote on a project
(define-read-only (get-vote (donor principal) (project-id uint))
  (map-get? donor-votes { donor: donor, project-id: project-id })
)

;; Get treasury balance
(define-read-only (get-treasury-balance)
  (var-get treasury-balance)
)

;; Get total donation weight
(define-read-only (get-total-weight)
  (var-get total-donation-weight)
)

;; Get project count
(define-read-only (get-project-count)
  (var-get project-counter)
)

;; Get impact oracle
(define-read-only (get-impact-oracle)
  (var-get impact-oracle)
)

;; Check if address is a donor
(define-read-only (check-is-donor (address principal))
  (is-some (map-get? donors address))
)

;; Get voting status for a project
(define-read-only (get-voting-status (project-id uint))
  (match (map-get? projects project-id)
    project
    (ok {
      votes-for: (get votes-for project),
      votes-against: (get votes-against project),
      voting-ends-at: (get voting-ends-at project),
      is-active: (and
        (is-eq (get status project) "voting")
        (<= stacks-block-height (get voting-ends-at project))
      ),
      quorum-threshold: (/ (* (var-get total-donation-weight) QUORUM-PERCENTAGE) u100)
    })
    ERR-PROJECT-NOT-FOUND
  )
)

;; Calculate project impact efficiency (funding vs impact)
(define-read-only (get-impact-efficiency (project-id uint))
  (match (map-get? projects project-id)
    project
    (if (and (get impact-recorded project) (> (get current-funding project) u0))
      (ok (/ (* (get impact-score project) u1000000) (get current-funding project)))
      (ok u0)
    )
    ERR-PROJECT-NOT-FOUND
  )
)
