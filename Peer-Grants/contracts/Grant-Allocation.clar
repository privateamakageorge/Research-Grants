;; Decentralized Research Funding Protocol Smart Contract
;; A blockchain-based grant distribution system enabling transparent, peer-reviewed funding allocation
;; Researchers submit funding proposals which undergo evaluation by authorized reviewers
;; Approved proposals meeting quality thresholds receive automatic fund disbursement

;; Contract governance and ownership configuration
(define-constant admin-address tx-sender)

;; Proposal content constraints
(define-constant max-title-length u200)
(define-constant max-description-length u2000)

;; Financial parameters and limits
(define-constant min-funding-request u1000000)
(define-constant max-funding-request u100000000000)
(define-constant max-treasury-capacity u1000000000000)

;; Evaluation process parameters
(define-constant review-period-blocks u144)
(define-constant min-required-reviews u3)
(define-constant max-score-value u100)
(define-constant approval-threshold-score u70)

;; Error codes for access control violations
(define-constant ERR-UNAUTHORIZED-ACCESS (err u100))
(define-constant ERR-NOT-AUTHORIZED-EVALUATOR (err u111))

;; Error codes for proposal lifecycle issues
(define-constant ERR-PROPOSAL-NOT-FOUND (err u101))
(define-constant ERR-PROPOSAL-ALREADY-EXISTS (err u105))
(define-constant ERR-PROPOSAL-ALREADY-EVALUATED (err u106))
(define-constant ERR-PROPOSAL-ALREADY-FUNDED (err u112))
(define-constant ERR-PROPOSAL-NOT-APPROVED (err u113))

;; Error codes for validation failures
(define-constant ERR-INVALID-PROPOSAL-TITLE (err u102))
(define-constant ERR-INVALID-PROPOSAL-DESCRIPTION (err u103))
(define-constant ERR-INVALID-FUNDING-AMOUNT (err u104))
(define-constant ERR-INVALID-SCORE (err u110))
(define-constant ERR-INVALID-EVALUATOR (err u117))

;; Error codes for evaluation timing and requirements
(define-constant ERR-EVALUATION-PERIOD-NOT-ENDED (err u107))
(define-constant ERR-EVALUATION-PERIOD-ACTIVE (err u114))
(define-constant ERR-EVALUATOR-ALREADY-VOTED (err u109))
(define-constant ERR-INSUFFICIENT-EVALUATIONS (err u115))

;; Error codes for financial operations
(define-constant ERR-INSUFFICIENT-CONTRACT-BALANCE (err u108))
(define-constant ERR-CONTRACT-BALANCE-OVERFLOW (err u118))
(define-constant ERR-TRANSFER-FAILED (err u116))

;; Protocol state variables tracking proposal numbering and funding metrics
(define-data-var next-proposal-identifier uint u1)
(define-data-var total-distributed-funds uint u0)
(define-data-var available-treasury-funds uint u0)

;; Primary data store for all research proposals with evaluation results
(define-map proposals-registry
    { proposal-identifier: uint }
    {
        project-title: (string-ascii 200),
        project-description: (string-ascii 2000),
        principal-investigator: principal,
        requested-funding: uint,
        block-submitted: uint,
        current-status: (string-ascii 20),
        accumulated-score: uint,
        total-reviews: uint,
        average-score: uint
    }
)

;; Detailed evaluation records from individual reviewers
(define-map reviewer-assessments
    { proposal-identifier: uint, reviewer-address: principal }
    {
        score-technical: uint,
        score-innovation: uint,
        score-feasibility: uint,
        score-impact: uint,
        score-composite: uint,
        block-evaluated: uint
    }
)

;; Authorized reviewer registry with activity tracking
(define-map authorized-reviewers
    { reviewer-address: principal }
    { 
        is-active: bool,
        completed-reviews: uint,
        reviewer-reputation: uint
    }
)

;; Historical record of completed funding transactions
(define-map funding-disbursements
    { proposal-identifier: uint }
    {
        disbursed-amount: uint,
        block-disbursed: uint,
        transaction-reference: (optional (buff 32))
    }
)

;; Retrieves full proposal data including evaluation metrics
(define-read-only (fetch-proposal-data (proposal-identifier uint))
    (map-get? proposals-registry { proposal-identifier: proposal-identifier })
)

;; Retrieves specific evaluation submitted by a reviewer for a proposal
(define-read-only (fetch-reviewer-assessment (proposal-identifier uint) (reviewer-address principal))
    (map-get? reviewer-assessments { proposal-identifier: proposal-identifier, reviewer-address: reviewer-address })
)

;; Checks whether an address has active reviewer authorization
(define-read-only (is-authorized-reviewer (reviewer-address principal))
    (match (map-get? authorized-reviewers { reviewer-address: reviewer-address })
        reviewer-info (get is-active reviewer-info)
        false
    )
)

;; Returns current protocol metrics including proposal count and financial status
(define-read-only (fetch-protocol-metrics)
    {
        upcoming-proposal-id: (var-get next-proposal-identifier),
        cumulative-funding-distributed: (var-get total-distributed-funds),
        current-treasury-balance: (var-get available-treasury-funds)
    }
)

;; Retrieves disbursement record for a specific funded proposal
(define-read-only (fetch-disbursement-details (proposal-identifier uint))
    (map-get? funding-disbursements { proposal-identifier: proposal-identifier })
)

;; Determines if the review period has expired based on block height
(define-read-only (is-review-period-complete (block-submitted uint))
    (>= (- block-height block-submitted) review-period-blocks)
)

;; Validates that proposal title meets length requirements
(define-private (is-valid-title (project-title (string-ascii 200)))
    (and 
        (> (len project-title) u0)
        (<= (len project-title) max-title-length)
    )
)

;; Validates that proposal description meets length requirements
(define-private (is-valid-description (project-description (string-ascii 2000)))
    (and 
        (> (len project-description) u0)
        (<= (len project-description) max-description-length)
    )
)

;; Validates that funding amount is within acceptable range
(define-private (is-valid-funding-amount (requested-funding uint))
    (and 
        (>= requested-funding min-funding-request)
        (<= requested-funding max-funding-request)
    )
)

;; Validates that evaluation score does not exceed maximum allowed
(define-private (is-valid-score (score-value uint))
    (<= score-value max-score-value)
)

;; Validates that principal address is eligible to be a reviewer
(define-private (is-valid-reviewer-address (reviewer-address principal))
    (and
        (not (is-eq reviewer-address (as-contract tx-sender)))
        (not (is-eq reviewer-address admin-address))
        true
    )
)

;; Validates that treasury deposit won't exceed capacity limits
(define-private (is-valid-treasury-deposit (deposit-amount uint))
    (let 
        (
            (current-balance (var-get available-treasury-funds))
            (new-balance (+ current-balance deposit-amount))
        )
        (and
            (> deposit-amount u0)
            (> new-balance current-balance)
            (<= new-balance max-treasury-capacity)
        )
    )
)

;; Calculates weighted composite score from evaluation components
(define-private (calculate-composite-score (score-technical uint) (score-innovation uint) (score-feasibility uint) (score-impact uint))
    (/ (+ (* score-technical u25) (* score-innovation u30) (* score-feasibility u25) (* score-impact u20)) u100)
)

;; Allows researchers to submit new funding proposals for peer review
(define-public (submit-funding-proposal 
    (project-title (string-ascii 200)) 
    (project-description (string-ascii 2000)) 
    (requested-funding uint))
    (let 
        (
            (new-identifier (var-get next-proposal-identifier))
        )
        (asserts! (is-valid-title project-title) ERR-INVALID-PROPOSAL-TITLE)
        (asserts! (is-valid-description project-description) ERR-INVALID-PROPOSAL-DESCRIPTION)
        (asserts! (is-valid-funding-amount requested-funding) ERR-INVALID-FUNDING-AMOUNT)
        
        (map-set proposals-registry
            { proposal-identifier: new-identifier }
            {
                project-title: project-title,
                project-description: project-description,
                principal-investigator: tx-sender,
                requested-funding: requested-funding,
                block-submitted: block-height,
                current-status: "pending",
                accumulated-score: u0,
                total-reviews: u0,
                average-score: u0
            }
        )
        
        (var-set next-proposal-identifier (+ new-identifier u1))
        
        (ok new-identifier)
    )
)

;; Allows authorized reviewers to submit detailed evaluation scores
(define-public (submit-review 
    (proposal-identifier uint) 
    (score-technical uint) 
    (score-innovation uint) 
    (score-feasibility uint) 
    (score-impact uint))
    (let 
        (
            (proposal-info (unwrap! (fetch-proposal-data proposal-identifier) ERR-PROPOSAL-NOT-FOUND))
            (calculated-score (calculate-composite-score score-technical score-innovation score-feasibility score-impact))
        )
        (asserts! (is-authorized-reviewer tx-sender) ERR-NOT-AUTHORIZED-EVALUATOR)
        (asserts! (is-valid-score score-technical) ERR-INVALID-SCORE)
        (asserts! (is-valid-score score-innovation) ERR-INVALID-SCORE)
        (asserts! (is-valid-score score-feasibility) ERR-INVALID-SCORE)
        (asserts! (is-valid-score score-impact) ERR-INVALID-SCORE)
        (asserts! (is-none (fetch-reviewer-assessment proposal-identifier tx-sender)) ERR-EVALUATOR-ALREADY-VOTED)
        (asserts! (not (is-review-period-complete (get block-submitted proposal-info))) ERR-EVALUATION-PERIOD-NOT-ENDED)
        
        (map-set reviewer-assessments
            { proposal-identifier: proposal-identifier, reviewer-address: tx-sender }
            {
                score-technical: score-technical,
                score-innovation: score-innovation,
                score-feasibility: score-feasibility,
                score-impact: score-impact,
                score-composite: calculated-score,
                block-evaluated: block-height
            }
        )
        
        (map-set proposals-registry
            { proposal-identifier: proposal-identifier }
            (merge proposal-info {
                accumulated-score: (+ (get accumulated-score proposal-info) calculated-score),
                total-reviews: (+ (get total-reviews proposal-info) u1)
            })
        )
        
        (match (map-get? authorized-reviewers { reviewer-address: tx-sender })
            reviewer-info
            (map-set authorized-reviewers
                { reviewer-address: tx-sender }
                (merge reviewer-info {
                    completed-reviews: (+ (get completed-reviews reviewer-info) u1)
                })
            )
            false
        )
        
        (ok calculated-score)
    )
)

;; Finalizes proposal evaluation and determines approval status after review period
(define-public (finalize-proposal-review (proposal-identifier uint))
    (let 
        (
            (proposal-info (unwrap! (fetch-proposal-data proposal-identifier) ERR-PROPOSAL-NOT-FOUND))
            (computed-average (if (> (get total-reviews proposal-info) u0)
                           (/ (get accumulated-score proposal-info) (get total-reviews proposal-info))
                           u0))
            (final-status (if (>= computed-average approval-threshold-score) "approved" "rejected"))
        )
        (asserts! (is-review-period-complete (get block-submitted proposal-info)) ERR-EVALUATION-PERIOD-ACTIVE)
        (asserts! (>= (get total-reviews proposal-info) min-required-reviews) ERR-INSUFFICIENT-EVALUATIONS)
        (asserts! (is-eq (get current-status proposal-info) "pending") ERR-PROPOSAL-ALREADY-EVALUATED)
        
        (map-set proposals-registry
            { proposal-identifier: proposal-identifier }
            (merge proposal-info {
                current-status: final-status,
                average-score: computed-average
            })
        )
        
        (ok { final-score: computed-average, status: final-status })
    )
)

;; Executes automatic fund transfer to approved proposal researchers
(define-public (disburse-approved-funding (proposal-identifier uint))
    (let 
        (
            (proposal-info (unwrap! (fetch-proposal-data proposal-identifier) ERR-PROPOSAL-NOT-FOUND))
            (transfer-amount (get requested-funding proposal-info))
        )
        (asserts! (is-eq (get current-status proposal-info) "approved") ERR-PROPOSAL-NOT-APPROVED)
        (asserts! (is-none (fetch-disbursement-details proposal-identifier)) ERR-PROPOSAL-ALREADY-FUNDED)
        (asserts! (>= (var-get available-treasury-funds) transfer-amount) ERR-INSUFFICIENT-CONTRACT-BALANCE)
        
        (match (stx-transfer? transfer-amount (as-contract tx-sender) (get principal-investigator proposal-info))
            transfer-success
            (begin
                (var-set available-treasury-funds (- (var-get available-treasury-funds) transfer-amount))
                (var-set total-distributed-funds (+ (var-get total-distributed-funds) transfer-amount))
                
                (map-set funding-disbursements
                    { proposal-identifier: proposal-identifier }
                    {
                        disbursed-amount: transfer-amount,
                        block-disbursed: block-height,
                        transaction-reference: none
                    }
                )
                
                (map-set proposals-registry
                    { proposal-identifier: proposal-identifier }
                    (merge proposal-info { current-status: "funded" })
                )
                
                (ok transfer-amount)
            )
            transfer-error ERR-TRANSFER-FAILED
        )
    )
)

;; Grants evaluation privileges to qualified peer reviewers
(define-public (add-authorized-reviewer (reviewer-address principal))
    (begin
        (asserts! (is-eq tx-sender admin-address) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-reviewer-address reviewer-address) ERR-INVALID-EVALUATOR)
        
        (map-set authorized-reviewers
            { reviewer-address: reviewer-address }
            {
                is-active: true,
                completed-reviews: u0,
                reviewer-reputation: u50
            }
        )
        
        (ok true)
    )
)

;; Removes evaluation privileges from reviewers
(define-public (remove-authorized-reviewer (reviewer-address principal))
    (begin
        (asserts! (is-eq tx-sender admin-address) ERR-UNAUTHORIZED-ACCESS)
        (asserts! (is-valid-reviewer-address reviewer-address) ERR-INVALID-EVALUATOR)
        
        (map-set authorized-reviewers
            { reviewer-address: reviewer-address }
            {
                is-active: false,
                completed-reviews: u0,
                reviewer-reputation: u0
            }
        )
        
        (ok true)
    )
)

;; Adds funds to contract treasury for future grant distributions
(define-public (fund-treasury (deposit-amount uint))
    (begin
        (asserts! (is-valid-treasury-deposit deposit-amount) ERR-CONTRACT-BALANCE-OVERFLOW)
        
        (try! (stx-transfer? deposit-amount tx-sender (as-contract tx-sender)))
        (var-set available-treasury-funds (+ (var-get available-treasury-funds) deposit-amount))
        
        (ok (var-get available-treasury-funds))
    )
)