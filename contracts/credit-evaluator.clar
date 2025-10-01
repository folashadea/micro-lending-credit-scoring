;; Micro-Lending Credit Evaluator Smart Contract
;; Decentralized credit scoring system using alternative data sources for unbanked populations
;; Analyzes mobile payment history, social behavior, and stability factors for micro-lending

;; constants
(define-constant CONTRACT_OWNER tx-sender)
(define-constant ERR_NOT_AUTHORIZED (err u100))
(define-constant ERR_INVALID_AMOUNT (err u101))
(define-constant ERR_LOAN_NOT_FOUND (err u102))
(define-constant ERR_INSUFFICIENT_FUNDS (err u103))
(define-constant ERR_INVALID_SCORE (err u104))
(define-constant ERR_LOAN_ALREADY_ACTIVE (err u105))
(define-constant ERR_REPAYMENT_OVERDUE (err u106))
(define-constant ERR_INVALID_DATA (err u107))
(define-constant ERR_CONTRACT_PAUSED (err u108))
(define-constant ERR_MINIMUM_SCORE_NOT_MET (err u109))

;; Loan status constants
(define-constant STATUS_PENDING u0)
(define-constant STATUS_APPROVED u1)
(define-constant STATUS_ACTIVE u2)
(define-constant STATUS_REPAID u3)
(define-constant STATUS_DEFAULTED u4)
(define-constant STATUS_REJECTED u5)

;; Credit scoring parameters
(define-constant MIN_CREDIT_SCORE u300) ;; Minimum score for loan approval
(define-constant MAX_CREDIT_SCORE u900) ;; Maximum achievable score
(define-constant MIN_LOAN_AMOUNT u10000000) ;; $10 with 6 decimals
(define-constant MAX_LOAN_AMOUNT u500000000) ;; $500 with 6 decimals
(define-constant BASE_INTEREST_RATE u500) ;; 5% base rate (in basis points)
(define-constant MAX_INTEREST_RATE u2500) ;; 25% maximum rate

;; Scoring weights (total = 100)
(define-constant PAYMENT_HISTORY_WEIGHT u40)
(define-constant TRANSACTION_FREQUENCY_WEIGHT u25)
(define-constant SOCIAL_BEHAVIOR_WEIGHT u20)
(define-constant STABILITY_FACTORS_WEIGHT u15)

;; data variables
(define-data-var contract-paused bool false)
(define-data-var total-loans uint u0)
(define-data-var total-funded uint u0)
(define-data-var next-loan-id uint u1)
(define-data-var lending-pool-balance uint u0)
(define-data-var default-rate uint u0) ;; in basis points

;; Alternative data sources for credit scoring
(define-map mobile-payment-history
  { user: principal }
  {
    total-transactions: uint,
    average-amount: uint,
    frequency-score: uint,
    merchant-diversity: uint,
    payment-consistency: uint,
    last-updated: uint
  }
)

;; Social behavior indicators
(define-map social-indicators
  { user: principal }
  {
    network-stability: uint,
    communication-patterns: uint,
    app-usage-score: uint,
    location-consistency: uint,
    device-stability: uint
  }
)

;; Stability and employment factors
(define-map stability-factors
  { user: principal }
  {
    employment-indicator: uint,
    income-stability: uint,
    residence-stability: uint,
    financial-behavior: uint,
    emergency-fund-indicator: uint
  }
)

;; Comprehensive credit profiles
(define-map credit-profiles
  { user: principal }
  {
    overall-score: uint,
    risk-category: uint, ;; 1=low, 2=medium, 3=high
    last-assessment: uint,
    total-loans: uint,
    successful-repayments: uint,
    default-count: uint
  }
)

;; Loan records
(define-map loans
  { loan-id: uint }
  {
    borrower: principal,
    amount: uint,
    interest-rate: uint,
    term-days: uint,
    status: uint,
    credit-score-at-approval: uint,
    created-at: uint,
    due-date: uint,
    repaid-amount: uint,
    funded-by: (list 10 principal)
  }
)

;; P2P lending pool contributions
(define-map lender-contributions
  { lender: principal }
  {
    total-contributed: uint,
    active-loans: uint,
    total-returns: uint,
    risk-preference: uint, ;; 1=conservative, 2=moderate, 3=aggressive
    auto-invest: bool
  }
)

;; Repayment tracking
(define-map repayment-schedule
  { loan-id: uint, payment-number: uint }
  {
    due-date: uint,
    amount-due: uint,
    amount-paid: uint,
    paid-date: (optional uint),
    late-days: uint
  }
)

;; User reputation and history
(define-map user-reputation
  { user: principal }
  {
    trust-score: uint,
    community-rating: uint,
    verified-identity: bool,
    kyc-level: uint,
    referral-count: uint
  }
)

;; private functions

;; Calculate payment history score (0-100)
(define-private (calculate-payment-score (user principal))
  (let
    (
      (payment-data (default-to
        { total-transactions: u0, average-amount: u0, frequency-score: u0, merchant-diversity: u0, payment-consistency: u0, last-updated: u0 }
        (map-get? mobile-payment-history { user: user })
      ))
      (base-score (if (> (/ (get total-transactions payment-data) u10) u100) u100 (/ (get total-transactions payment-data) u10)))
      (consistency-bonus (/ (get payment-consistency payment-data) u10))
      (diversity-bonus (/ (get merchant-diversity payment-data) u5))
    )
    (if (> (+ base-score consistency-bonus diversity-bonus) u100) u100 (+ base-score consistency-bonus diversity-bonus))
  )
)

;; Calculate social behavior score (0-100)
(define-private (calculate-social-score (user principal))
  (let
    (
      (social-data (default-to
        { network-stability: u50, communication-patterns: u50, app-usage-score: u50, location-consistency: u50, device-stability: u50 }
        (map-get? social-indicators { user: user })
      ))
      (network-score (/ (get network-stability social-data) u1))
      (pattern-score (/ (get communication-patterns social-data) u1))
      (usage-score (/ (get app-usage-score social-data) u1))
      (location-score (/ (get location-consistency social-data) u1))
      (device-score (/ (get device-stability social-data) u1))
    )
    (/ (+ network-score pattern-score usage-score location-score device-score) u5)
  )
)

;; Calculate stability score (0-100)
(define-private (calculate-stability-score (user principal))
  (let
    (
      (stability-data (default-to
        { employment-indicator: u50, income-stability: u50, residence-stability: u50, financial-behavior: u50, emergency-fund-indicator: u50 }
        (map-get? stability-factors { user: user })
      ))
      (employment-score (/ (get employment-indicator stability-data) u1))
      (income-score (/ (get income-stability stability-data) u1))
      (residence-score (/ (get residence-stability stability-data) u1))
      (financial-score (/ (get financial-behavior stability-data) u1))
      (emergency-score (/ (get emergency-fund-indicator stability-data) u1))
    )
    (/ (+ employment-score income-score residence-score financial-score emergency-score) u5)
  )
)

;; Calculate comprehensive credit score (300-900 scale)
(define-private (calculate-overall-credit-score (user principal))
  (let
    (
      (payment-score (calculate-payment-score user))
      (social-score (calculate-social-score user))
      (stability-score (calculate-stability-score user))
      (weighted-score (+ (* payment-score PAYMENT_HISTORY_WEIGHT)
                        (* (if (> (/ (* payment-score u4) u10) u100) u100 (/ (* payment-score u4) u10)) TRANSACTION_FREQUENCY_WEIGHT)
                        (* social-score SOCIAL_BEHAVIOR_WEIGHT)
                        (* stability-score STABILITY_FACTORS_WEIGHT)))
      (normalized-score (/ weighted-score u100))
      (final-score (+ MIN_CREDIT_SCORE (* normalized-score (- MAX_CREDIT_SCORE MIN_CREDIT_SCORE))))
    )
    (/ final-score u100)
  )
)

;; Determine risk category based on score
(define-private (get-risk-category (score uint))
  (if (<= score u500) u3 ;; High risk
      (if (<= score u700) u2 ;; Medium risk
          u1)) ;; Low risk
)

;; Calculate interest rate based on credit score
(define-private (calculate-interest-rate (credit-score uint))
  (let
    (
      (risk-multiplier (if (<= credit-score u500) u5 ;; High risk: 5x base rate
                          (if (<= credit-score u700) u3 ;; Medium risk: 3x base rate
                              u2))) ;; Low risk: 2x base rate
      (calculated-rate (* BASE_INTEREST_RATE risk-multiplier))
    )
    (if (> calculated-rate MAX_INTEREST_RATE) MAX_INTEREST_RATE calculated-rate)
  )
)

;; Update user credit profile
(define-private (update-credit-profile (user principal) (new-score uint))
  (let
    (
      (current-profile (default-to
        { overall-score: u0, risk-category: u3, last-assessment: u0, total-loans: u0, successful-repayments: u0, default-count: u0 }
        (map-get? credit-profiles { user: user })
      ))
      (risk-cat (get-risk-category new-score))
    )
    (map-set credit-profiles
      { user: user }
      {
        overall-score: new-score,
        risk-category: risk-cat,
        last-assessment: stacks-block-height,
        total-loans: (get total-loans current-profile),
        successful-repayments: (get successful-repayments current-profile),
        default-count: (get default-count current-profile)
      }
    )
  )
)

;; public functions

;; Update mobile payment data (for credit scoring)
(define-public (update-payment-data (total-txns uint) (avg-amount uint) (frequency uint) 
                                   (diversity uint) (consistency uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (and (> total-txns u0) (> avg-amount u0)) ERR_INVALID_DATA)
    
    (ok (map-set mobile-payment-history
      { user: tx-sender }
      {
        total-transactions: total-txns,
        average-amount: avg-amount,
        frequency-score: (if (> frequency u100) u100 frequency),
        merchant-diversity: (if (> diversity u100) u100 diversity),
        payment-consistency: (if (> consistency u100) u100 consistency),
        last-updated: stacks-block-height
      }
    ))
  )
)

;; Update social behavior indicators
(define-public (update-social-data (network-stability uint) (communication uint) 
                                  (app-usage uint) (location uint) (device uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (and (<= network-stability u100) (<= communication u100) 
                  (<= app-usage u100) (<= location u100) (<= device u100)) ERR_INVALID_DATA)
    
    (ok (map-set social-indicators
      { user: tx-sender }
      {
        network-stability: network-stability,
        communication-patterns: communication,
        app-usage-score: app-usage,
        location-consistency: location,
        device-stability: device
      }
    ))
  )
)

;; Update stability factors
(define-public (update-stability-data (employment uint) (income uint) (residence uint) 
                                     (financial uint) (emergency uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (and (<= employment u100) (<= income u100) (<= residence u100) 
                  (<= financial u100) (<= emergency u100)) ERR_INVALID_DATA)
    
    (ok (map-set stability-factors
      { user: tx-sender }
      {
        employment-indicator: employment,
        income-stability: income,
        residence-stability: residence,
        financial-behavior: financial,
        emergency-fund-indicator: emergency
      }
    ))
  )
)

;; Assess comprehensive credit score
(define-public (assess-credit-score)
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    
    (let
      (
        (credit-score (calculate-overall-credit-score tx-sender))
      )
      (update-credit-profile tx-sender credit-score)
      
      (ok {
        credit-score: credit-score,
        risk-category: (get-risk-category credit-score),
        eligible-for-loan: (>= credit-score MIN_CREDIT_SCORE),
        max-loan-amount: (if (>= credit-score MIN_CREDIT_SCORE)
                           (if (> (* credit-score u100000) MAX_LOAN_AMOUNT) MAX_LOAN_AMOUNT (* credit-score u100000))
                           u0),
        estimated-rate: (calculate-interest-rate credit-score)
      })
    )
  )
)

;; Apply for micro-loan
(define-public (apply-for-loan (amount uint) (term-days uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (and (>= amount MIN_LOAN_AMOUNT) (<= amount MAX_LOAN_AMOUNT)) ERR_INVALID_AMOUNT)
    (asserts! (and (>= term-days u7) (<= term-days u365)) ERR_INVALID_DATA)
    
    (let
      (
        (credit-score (calculate-overall-credit-score tx-sender))
        (max-eligible-amount (if (> (* credit-score u100000) MAX_LOAN_AMOUNT) MAX_LOAN_AMOUNT (* credit-score u100000)))
        (interest-rate (calculate-interest-rate credit-score))
        (loan-id (var-get next-loan-id))
      )
      (asserts! (>= credit-score MIN_CREDIT_SCORE) ERR_MINIMUM_SCORE_NOT_MET)
      (asserts! (<= amount max-eligible-amount) ERR_INVALID_AMOUNT)
      (asserts! (>= (var-get lending-pool-balance) amount) ERR_INSUFFICIENT_FUNDS)
      
      ;; Create loan record
      (map-set loans
        { loan-id: loan-id }
        {
          borrower: tx-sender,
          amount: amount,
          interest-rate: interest-rate,
          term-days: term-days,
          status: STATUS_APPROVED,
          credit-score-at-approval: credit-score,
          created-at: stacks-block-height,
          due-date: (+ stacks-block-height term-days),
          repaid-amount: u0,
          funded-by: (list)
        }
      )
      
      ;; Update counters
      (var-set next-loan-id (+ loan-id u1))
      (var-set total-loans (+ (var-get total-loans) u1))
      (var-set lending-pool-balance (- (var-get lending-pool-balance) amount))
      
      ;; Update user profile
      (update-credit-profile tx-sender credit-score)
      
      (ok {
        loan-id: loan-id,
        amount: amount,
        interest-rate: interest-rate,
        term-days: term-days,
        due-date: (+ stacks-block-height term-days)
      })
    )
  )
)

;; Fund lending pool (for P2P lenders)
(define-public (fund-lending-pool (amount uint) (risk-preference uint))
  (begin
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    (asserts! (and (>= risk-preference u1) (<= risk-preference u3)) ERR_INVALID_DATA)
    
    ;; Update lender contribution record
    (let
      (
        (current-contribution (default-to
          { total-contributed: u0, active-loans: u0, total-returns: u0, risk-preference: u2, auto-invest: false }
          (map-get? lender-contributions { lender: tx-sender })
        ))
      )
      (map-set lender-contributions
        { lender: tx-sender }
        {
          total-contributed: (+ (get total-contributed current-contribution) amount),
          active-loans: (get active-loans current-contribution),
          total-returns: (get total-returns current-contribution),
          risk-preference: risk-preference,
          auto-invest: (get auto-invest current-contribution)
        }
      )
    )
    
    ;; Update pool balance
    (var-set lending-pool-balance (+ (var-get lending-pool-balance) amount))
    (var-set total-funded (+ (var-get total-funded) amount))
    
    (ok { 
      pool-balance: (var-get lending-pool-balance),
      contribution: amount,
      lender: tx-sender
    })
  )
)

;; Repay loan
(define-public (repay-loan (loan-id uint) (amount uint))
  (let
    (
      (loan-data (unwrap! (map-get? loans { loan-id: loan-id }) ERR_LOAN_NOT_FOUND))
    )
    (asserts! (not (var-get contract-paused)) ERR_CONTRACT_PAUSED)
    (asserts! (is-eq (get borrower loan-data) tx-sender) ERR_NOT_AUTHORIZED)
    (asserts! (is-eq (get status loan-data) STATUS_APPROVED) ERR_LOAN_NOT_FOUND)
    (asserts! (> amount u0) ERR_INVALID_AMOUNT)
    
    (let
      (
        (total-due (+ (get amount loan-data) (/ (* (get amount loan-data) (get interest-rate loan-data)) u10000)))
        (new-repaid-amount (+ (get repaid-amount loan-data) amount))
        (is-fully-repaid (>= new-repaid-amount total-due))
      )
      ;; Update loan record
      (map-set loans
        { loan-id: loan-id }
        (merge loan-data {
          repaid-amount: new-repaid-amount,
          status: (if is-fully-repaid STATUS_REPAID (get status loan-data))
        })
      )
      
      ;; Update user credit profile if fully repaid
      (if is-fully-repaid
        (let
          (
            (current-profile (unwrap! (map-get? credit-profiles { user: tx-sender }) ERR_INVALID_DATA))
          )
          (map-set credit-profiles
            { user: tx-sender }
            (merge current-profile {
              successful-repayments: (+ (get successful-repayments current-profile) u1)
            })
          )
        )
        true
      )
      
      ;; Return funds to pool if overpaid
      (if (> new-repaid-amount total-due)
        (var-set lending-pool-balance (+ (var-get lending-pool-balance) (- new-repaid-amount total-due)))
        true
      )
      
      (ok {
        loan-id: loan-id,
        amount-repaid: amount,
        total-repaid: new-repaid-amount,
        remaining-balance: (if (> total-due new-repaid-amount) (- total-due new-repaid-amount) u0),
        fully-repaid: is-fully-repaid
      })
    )
  )
)

;; Get user credit profile
(define-read-only (get-credit-profile (user principal))
  (default-to
    { overall-score: u0, risk-category: u3, last-assessment: u0, total-loans: u0, successful-repayments: u0, default-count: u0 }
    (map-get? credit-profiles { user: user })
  )
)

;; Get loan information
(define-read-only (get-loan-info (loan-id uint))
  (map-get? loans { loan-id: loan-id })
)

;; Get lending pool statistics
(define-read-only (get-pool-stats)
  {
    total-balance: (var-get lending-pool-balance),
    total-loans: (var-get total-loans),
    total-funded: (var-get total-funded),
    default-rate: (var-get default-rate)
  }
)

;; Emergency pause (owner only)
(define-public (pause-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set contract-paused true)
    (ok true)
  )
)

;; Resume contract (owner only)
(define-public (resume-contract)
  (begin
    (asserts! (is-eq tx-sender CONTRACT_OWNER) ERR_NOT_AUTHORIZED)
    (var-set contract-paused false)
    (ok true)
  )
)

