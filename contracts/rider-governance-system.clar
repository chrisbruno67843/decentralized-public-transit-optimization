;; Rider Governance System Contract
;; Enable rider voting on transit improvements, manage service proposals,
;; coordinate community feedback, track satisfaction metrics, and ensure democratic governance

;; Error constants
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-NOT-FOUND (err u201))
(define-constant ERR-ALREADY-EXISTS (err u202))
(define-constant ERR-INVALID-PARAMS (err u203))
(define-constant ERR-VOTING-CLOSED (err u204))
(define-constant ERR-ALREADY-VOTED (err u205))
(define-constant ERR-INSUFFICIENT-TOKENS (err u206))
(define-constant ERR-PROPOSAL-EXPIRED (err u207))

;; Contract constants
(define-constant CONTRACT-OWNER tx-sender)
(define-constant MIN-PROPOSAL-THRESHOLD u100) ;; Minimum tokens to create proposal
(define-constant VOTING-PERIOD-BLOCKS u4032) ;; ~4 weeks
(define-constant QUORUM-PERCENTAGE u20) ;; 20% participation required
(define-constant IMPLEMENTATION-DELAY u1440) ;; ~10 days before implementation

;; Governance proposals
(define-map governance-proposals
  { proposal-id: uint }
  {
    title: (string-ascii 200),
    description: (string-ascii 500),
    proposer: principal,
    category: (string-ascii 30), ;; "route-change", "service-improvement", "policy", "infrastructure"
    target-route: (optional uint),
    implementation-cost: uint,
    expected-impact: (string-ascii 300),
    creation-date: uint,
    voting-start: uint,
    voting-end: uint,
    yes-votes: uint,
    no-votes: uint,
    abstain-votes: uint,
    total-participants: uint,
    status: (string-ascii 15), ;; "active", "passed", "rejected", "implemented", "expired"
    implementation-date: (optional uint)
  }
)

;; Rider profiles and governance tokens
(define-map rider-profiles
  { rider: principal }
  {
    username: (string-ascii 50),
    governance-tokens: uint,
    reputation-score: uint, ;; 0-100 based on participation quality
    total-proposals: uint,
    successful-proposals: uint,
    votes-cast: uint,
    last-active: uint,
    registration-date: uint,
    participation-level: (string-ascii 15) ;; "casual", "active", "dedicated", "expert"
  }
)

;; Voting records
(define-map proposal-votes
  { proposal-id: uint, voter: principal }
  {
    vote-type: (string-ascii 10), ;; "yes", "no", "abstain"
    vote-weight: uint, ;; Tokens used for voting
    voting-date: uint,
    reasoning: (optional (string-ascii 200))
  }
)

;; Community feedback and ratings
(define-map service-feedback
  { feedback-id: uint }
  {
    submitter: principal,
    route-id: (optional uint),
    service-category: (string-ascii 30), ;; "punctuality", "cleanliness", "safety", "accessibility"
    rating: uint, ;; 1-5 stars
    feedback-text: (string-ascii 400),
    submission-date: uint,
    verified: bool,
    helpful-votes: uint
  }
)

;; Stakeholder organizations (transit authorities, city councils)
(define-map stakeholders
  { stakeholder: principal }
  {
    organization-name: (string-ascii 100),
    organization-type: (string-ascii 30), ;; "transit-authority", "city-council", "community-group"
    decision-power: uint, ;; Weight in final decisions
    contact-info: (string-ascii 200),
    verified: bool,
    registration-date: uint
  }
)

;; Proposal implementation tracking
(define-map implementation-tracking
  { proposal-id: uint }
  {
    implementation-status: (string-ascii 20), ;; "planning", "in-progress", "completed", "cancelled"
    assigned-stakeholder: (optional principal),
    start-date: uint,
    expected-completion: uint,
    actual-completion: (optional uint),
    progress-percentage: uint,
    budget-allocated: uint,
    budget-spent: uint,
    performance-metrics: (string-ascii 300)
  }
)

;; Community satisfaction metrics
(define-map satisfaction-metrics
  { metric-id: uint }
  {
    route-id: (optional uint),
    service-aspect: (string-ascii 30),
    measurement-period: uint, ;; Block range
    satisfaction-score: uint, ;; 0-100
    response-count: uint,
    improvement-trend: (string-ascii 15), ;; "improving", "stable", "declining"
    last-updated: uint
  }
)

;; Token reward distribution
(define-map token-rewards
  { reward-id: uint }
  {
    recipient: principal,
    reward-type: (string-ascii 20), ;; "proposal", "voting", "feedback", "implementation"
    amount: uint,
    reason: (string-ascii 200),
    distribution-date: uint,
    claimed: bool
  }
)

;; Community challenges and initiatives
(define-map community-challenges
  { challenge-id: uint }
  {
    title: (string-ascii 150),
    description: (string-ascii 400),
    challenge-type: (string-ascii 25), ;; "service-improvement", "sustainability", "accessibility"
    creator: principal,
    reward-pool: uint,
    participation-count: uint,
    start-date: uint,
    end-date: uint,
    status: (string-ascii 10), ;; "active", "completed", "cancelled"
    winner: (optional principal)
  }
)

;; Data variables
(define-data-var next-proposal-id uint u1)
(define-data-var next-feedback-id uint u1)
(define-data-var next-metric-id uint u1)
(define-data-var next-reward-id uint u1)
(define-data-var next-challenge-id uint u1)
(define-data-var total-governance-tokens uint u1000000) ;; Total token supply
(define-data-var distributed-tokens uint u0)
(define-data-var active-proposals uint u0)
(define-data-var total-riders uint u0)

;; Register rider profile
(define-public (register-rider (username (string-ascii 50)))
  (begin
    (asserts! (> (len username) u0) ERR-INVALID-PARAMS)
    (asserts! (is-none (map-get? rider-profiles { rider: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set rider-profiles
      { rider: tx-sender }
      {
        username: username,
        governance-tokens: u50, ;; Initial token allocation
        reputation-score: u50, ;; Neutral starting reputation
        total-proposals: u0,
        successful-proposals: u0,
        votes-cast: u0,
        last-active: stacks-block-height,
        registration-date: stacks-block-height,
        participation-level: "casual"
      }
    )
    
    (var-set total-riders (+ (var-get total-riders) u1))
    (var-set distributed-tokens (+ (var-get distributed-tokens) u50))
    (ok true)
  )
)

;; Submit governance proposal
(define-public (submit-proposal
    (title (string-ascii 200))
    (description (string-ascii 500))
    (category (string-ascii 30))
    (target-route (optional uint))
    (implementation-cost uint)
    (expected-impact (string-ascii 300))
  )
  (let
    (
      (proposal-id (var-get next-proposal-id))
      (rider-data (unwrap! (map-get? rider-profiles { rider: tx-sender }) ERR-NOT-FOUND))
    )
    (asserts! (> (len title) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len description) u0) ERR-INVALID-PARAMS)
    (asserts! (>= (get governance-tokens rider-data) MIN-PROPOSAL-THRESHOLD) ERR-INSUFFICIENT-TOKENS)
    
    (map-set governance-proposals
      { proposal-id: proposal-id }
      {
        title: title,
        description: description,
        proposer: tx-sender,
        category: category,
        target-route: target-route,
        implementation-cost: implementation-cost,
        expected-impact: expected-impact,
        creation-date: stacks-block-height,
        voting-start: (+ stacks-block-height u144), ;; 1 day delay before voting
        voting-end: (+ stacks-block-height VOTING-PERIOD-BLOCKS),
        yes-votes: u0,
        no-votes: u0,
        abstain-votes: u0,
        total-participants: u0,
        status: "active",
        implementation-date: none
      }
    )
    
    ;; Update rider profile
    (map-set rider-profiles
      { rider: tx-sender }
      (merge rider-data {
        total-proposals: (+ (get total-proposals rider-data) u1),
        last-active: stacks-block-height
      })
    )
    
    (var-set next-proposal-id (+ proposal-id u1))
    (var-set active-proposals (+ (var-get active-proposals) u1))
    (ok proposal-id)
  )
)

;; Vote on proposal
(define-public (vote-on-proposal
    (proposal-id uint)
    (vote-type (string-ascii 10))
    (vote-weight uint)
    (reasoning (optional (string-ascii 200)))
  )
  (let
    (
      (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
      (rider-data (unwrap! (map-get? rider-profiles { rider: tx-sender }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get status proposal-data) "active") ERR-VOTING-CLOSED)
    (asserts! (>= stacks-block-height (get voting-start proposal-data)) ERR-VOTING-CLOSED)
    (asserts! (<= stacks-block-height (get voting-end proposal-data)) ERR-VOTING-CLOSED)
    (asserts! (is-none (map-get? proposal-votes { proposal-id: proposal-id, voter: tx-sender })) ERR-ALREADY-VOTED)
    (asserts! (<= vote-weight (get governance-tokens rider-data)) ERR-INSUFFICIENT-TOKENS)
    (asserts! (> vote-weight u0) ERR-INVALID-PARAMS)
    
    ;; Record vote
    (map-set proposal-votes
      { proposal-id: proposal-id, voter: tx-sender }
      {
        vote-type: vote-type,
        vote-weight: vote-weight,
        voting-date: stacks-block-height,
        reasoning: reasoning
      }
    )
    
    ;; Update proposal vote counts
    (let
      (
        (updated-proposal
          (if (is-eq vote-type "yes")
            (merge proposal-data {
              yes-votes: (+ (get yes-votes proposal-data) vote-weight),
              total-participants: (+ (get total-participants proposal-data) u1)
            })
            (if (is-eq vote-type "no")
              (merge proposal-data {
                no-votes: (+ (get no-votes proposal-data) vote-weight),
                total-participants: (+ (get total-participants proposal-data) u1)
              })
              (merge proposal-data {
                abstain-votes: (+ (get abstain-votes proposal-data) vote-weight),
                total-participants: (+ (get total-participants proposal-data) u1)
              })
            )
          )
        )
      )
      (map-set governance-proposals { proposal-id: proposal-id } updated-proposal)
    )
    
    ;; Update rider profile
    (map-set rider-profiles
      { rider: tx-sender }
      (merge rider-data {
        votes-cast: (+ (get votes-cast rider-data) u1),
        last-active: stacks-block-height,
        reputation-score: (if (<= (+ (get reputation-score rider-data) u2) u100)
                            (+ (get reputation-score rider-data) u2)
                            u100)
      })
    )
    
    (ok true)
  )
)

;; Finalize proposal voting
(define-public (finalize-proposal (proposal-id uint))
  (let
    (
      (proposal-data (unwrap! (map-get? governance-proposals { proposal-id: proposal-id }) ERR-NOT-FOUND))
    )
    (asserts! (is-eq (get status proposal-data) "active") ERR-VOTING-CLOSED)
    (asserts! (>= stacks-block-height (get voting-end proposal-data)) ERR-VOTING-CLOSED)
    
    ;; Calculate results and determine if proposal passes
    (let
      (
        (total-votes (+ (+ (get yes-votes proposal-data) (get no-votes proposal-data)) (get abstain-votes proposal-data)))
        (quorum-met (>= total-votes (/ (* (var-get total-riders) QUORUM-PERCENTAGE) u100)))
        (proposal-passed (and quorum-met (> (get yes-votes proposal-data) (get no-votes proposal-data))))
        (new-status (if proposal-passed "passed" "rejected"))
      )
      (map-set governance-proposals
        { proposal-id: proposal-id }
        (merge proposal-data { status: new-status })
      )
      
      ;; If passed, create implementation tracking
      (if proposal-passed
        (map-set implementation-tracking
          { proposal-id: proposal-id }
          {
            implementation-status: "planning",
            assigned-stakeholder: none,
            start-date: (+ stacks-block-height IMPLEMENTATION-DELAY),
            expected-completion: (+ stacks-block-height (* IMPLEMENTATION-DELAY u3)),
            actual-completion: none,
            progress-percentage: u0,
            budget-allocated: (get implementation-cost proposal-data),
            budget-spent: u0,
            performance-metrics: "Planning phase initiated"
          }
        )
        true
      )
      
      ;; Reward proposer if passed
      (if proposal-passed
        (begin
          (let
            (
              (proposer-data (unwrap-panic (map-get? rider-profiles { rider: (get proposer proposal-data) })))
            )
            (map-set rider-profiles
              { rider: (get proposer proposal-data) }
              (merge proposer-data {
                successful-proposals: (+ (get successful-proposals proposer-data) u1),
                governance-tokens: (+ (get governance-tokens proposer-data) u100),
                reputation-score: (if (<= (+ (get reputation-score proposer-data) u10) u100)
                                    (+ (get reputation-score proposer-data) u10)
                                    u100)
              })
            )
          )
          true
        )
        true
      )
      
      (var-set active-proposals (- (var-get active-proposals) u1))
      (ok proposal-passed)
    )
  )
)

;; Submit service feedback
(define-public (submit-feedback
    (route-id (optional uint))
    (service-category (string-ascii 30))
    (rating uint)
    (feedback-text (string-ascii 400))
  )
  (let
    (
      (feedback-id (var-get next-feedback-id))
      (rider-data (unwrap! (map-get? rider-profiles { rider: tx-sender }) ERR-NOT-FOUND))
    )
    (asserts! (and (>= rating u1) (<= rating u5)) ERR-INVALID-PARAMS)
    (asserts! (> (len service-category) u0) ERR-INVALID-PARAMS)
    
    (map-set service-feedback
      { feedback-id: feedback-id }
      {
        submitter: tx-sender,
        route-id: route-id,
        service-category: service-category,
        rating: rating,
        feedback-text: feedback-text,
        submission-date: stacks-block-height,
        verified: false,
        helpful-votes: u0
      }
    )
    
    ;; Reward user with tokens
    (map-set rider-profiles
      { rider: tx-sender }
      (merge rider-data {
        governance-tokens: (+ (get governance-tokens rider-data) u5),
        last-active: stacks-block-height
      })
    )
    
    (var-set next-feedback-id (+ feedback-id u1))
    (ok feedback-id)
  )
)

;; Register stakeholder organization
(define-public (register-stakeholder
    (organization-name (string-ascii 100))
    (organization-type (string-ascii 30))
    (decision-power uint)
    (contact-info (string-ascii 200))
  )
  (begin
    (asserts! (> (len organization-name) u0) ERR-INVALID-PARAMS)
    (asserts! (> (len organization-type) u0) ERR-INVALID-PARAMS)
    (asserts! (is-none (map-get? stakeholders { stakeholder: tx-sender })) ERR-ALREADY-EXISTS)
    
    (map-set stakeholders
      { stakeholder: tx-sender }
      {
        organization-name: organization-name,
        organization-type: organization-type,
        decision-power: decision-power,
        contact-info: contact-info,
        verified: false,
        registration-date: stacks-block-height
      }
    )
    
    (ok true)
  )
)

;; Distribute token rewards
(define-public (distribute-tokens
    (recipient principal)
    (reward-type (string-ascii 20))
    (amount uint)
    (reason (string-ascii 200))
  )
  (let
    (
      (reward-id (var-get next-reward-id))
    )
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> amount u0) ERR-INVALID-PARAMS)
    
    (map-set token-rewards
      { reward-id: reward-id }
      {
        recipient: recipient,
        reward-type: reward-type,
        amount: amount,
        reason: reason,
        distribution-date: stacks-block-height,
        claimed: false
      }
    )
    
    ;; Update recipient's token balance
    (let
      (
        (recipient-data (unwrap! (map-get? rider-profiles { rider: recipient }) ERR-NOT-FOUND))
      )
      (map-set rider-profiles
        { rider: recipient }
        (merge recipient-data { governance-tokens: (+ (get governance-tokens recipient-data) amount) })
      )
    )
    
    (var-set next-reward-id (+ reward-id u1))
    (var-set distributed-tokens (+ (var-get distributed-tokens) amount))
    (ok reward-id)
  )
)

;; Read-only functions
(define-read-only (get-proposal (proposal-id uint))
  (map-get? governance-proposals { proposal-id: proposal-id })
)

(define-read-only (get-rider-profile (rider principal))
  (map-get? rider-profiles { rider: rider })
)

(define-read-only (get-vote (proposal-id uint) (voter principal))
  (map-get? proposal-votes { proposal-id: proposal-id, voter: voter })
)

(define-read-only (get-feedback (feedback-id uint))
  (map-get? service-feedback { feedback-id: feedback-id })
)

(define-read-only (get-stakeholder (stakeholder principal))
  (map-get? stakeholders { stakeholder: stakeholder })
)

(define-read-only (get-implementation-status (proposal-id uint))
  (map-get? implementation-tracking { proposal-id: proposal-id })
)

(define-read-only (get-governance-stats)
  {
    total-governance-tokens: (var-get total-governance-tokens),
    distributed-tokens: (var-get distributed-tokens),
    active-proposals: (var-get active-proposals),
    total-riders: (var-get total-riders),
    next-proposal-id: (var-get next-proposal-id)
  }
)

;; Admin functions
(define-public (verify-stakeholder (stakeholder principal))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (let
      (
        (stakeholder-data (unwrap! (map-get? stakeholders { stakeholder: stakeholder }) ERR-NOT-FOUND))
      )
      (map-set stakeholders
        { stakeholder: stakeholder }
        (merge stakeholder-data { verified: true })
      )
      (ok true)
    )
  )
)

(define-public (update-token-supply (new-supply uint))
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)
    (asserts! (> new-supply (var-get total-governance-tokens)) ERR-INVALID-PARAMS)
    (var-set total-governance-tokens new-supply)
    (ok new-supply)
  )
)

