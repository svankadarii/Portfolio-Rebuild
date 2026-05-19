class PortfolioAdvisorService
  MODEL      = "claude-opus-4-7"
  MAX_TOKENS = 2000

  ADVICE_FIELDS = %w[
    summary
    risk_assessment
    rebalancing_rationale
    recommended_strategy
    execution_order
    tax_efficiency_tips
    alternative_allocations
    expected_outcomes
    risk_factors
  ].freeze

  def initialize(portfolio, analysis, suggestions)
    @portfolio   = portfolio
    @analysis    = analysis
    @suggestions = suggestions
  end

  def generate_advice
    prompt   = build_prompt
    response = call_claude(prompt)
    parse_response(response)
  rescue => e
    Rails.logger.error("PortfolioAdvisorService error: #{e.class} — #{e.message}")
    default_advice("Service error: #{e.message}")
  end

  private

  def call_claude(prompt)
    client = Anthropic::Client.new

    client.messages(
      parameters: {
        model:      MODEL,
        max_tokens: MAX_TOKENS,
        system:     system_prompt,
        messages:   [{ role: "user", content: prompt }]
      }
    )
  rescue Faraday::Error => e
    Rails.logger.error("PortfolioAdvisorService — Anthropic API network error: #{e.message}")
    nil
  end

  def build_prompt
    drift_lines = @analysis[:drift].map do |asset_class, pct|
      direction = pct.positive? ? "over-allocated" : "under-allocated"
      "  #{asset_class}: #{pct.abs.round(2)}pp #{direction}"
    end.join("\n")

    allocation_lines = @analysis[:current_allocation].map do |asset_class, pct|
      target = @analysis[:target_allocation][asset_class].to_f
      "  #{asset_class}: #{pct.round(2)}% current / #{target.round(2)}% target"
    end.join("\n")

    asset_breakdown_lines = Array(@analysis[:asset_allocation_breakdown]).map do |row|
      "  #{row[:asset_class]}: #{row[:holdings_count]} holdings, " \
        "$#{row[:total_value].round(2)} (#{row[:allocation_percentage].round(2)}%)"
    end.join("\n")

    trade_lines = if @suggestions.blank?
      "  No trades suggested at this time."
    else
      Array(@suggestions).map do |trade|
        "  #{trade['action']&.upcase} #{trade['quantity']} units of #{trade['symbol']} " \
          "(~$#{trade['estimated_cost'].to_f.round(2)}) via #{trade['account_type']}"
      end.join("\n")
    end

    <<~PROMPT
      PORTFOLIO SUMMARY:
      - Total Value: $#{@analysis[:total_value].round(2)} #{@portfolio.currency}
      - Holdings Count: #{@portfolio.holdings.size}
      - Rebalancing threshold: #{@portfolio.rebalance_threshold}%
      - Threshold breached: #{@analysis[:rebalancing_threshold_breached]}
      - Target Allocation: #{@analysis[:target_allocation].to_json}

      CURRENT vs TARGET ALLOCATION:
      #{allocation_lines}

      DRIFT FROM TARGET (positive = over-allocated):
      #{drift_lines}

      SUGGESTED TRADES:
      #{trade_lines}

      ASSET CLASS BREAKDOWN:
      #{asset_breakdown_lines}

      Please respond with a JSON object containing exactly these fields:
      #{ADVICE_FIELDS.map { |f| "- #{f}" }.join("\n")}

      For alternative_allocations, provide an array of objects each with: name, allocation (hash), rationale.
      For risk_factors, provide an array of strings.
      Return only valid JSON — no markdown fences, no prose outside the JSON object.
    PROMPT
  end

  def system_prompt
    <<~SYSTEM.strip
      You are a professional financial advisor specialising in Canadian investment portfolios.
      You provide clear, actionable advice that accounts for Canadian tax rules including:
      - TFSA (Tax-Free Savings Account): gains and withdrawals are tax-free
      - RRSP (Registered Retirement Savings Plan): contributions are tax-deductible; withdrawals are taxed as income
      - FHSA (First Home Savings Account): tax-deductible contributions; tax-free withdrawals for first home purchase
      - Non-registered accounts: capital gains are taxable at 50% inclusion rate; prioritise tax-loss harvesting
      - Superficial loss rule: repurchasing a sold security within 30 days denies the capital loss

      Always recommend executing trades in registered accounts (TFSA, RRSP, FHSA) before non-registered accounts
      to minimise taxable events. Respond only with the JSON object requested — no additional commentary.
    SYSTEM
  end

  def parse_response(response)
    return default_advice("No response from Claude") if response.nil?

    raw_text = response.dig("content", 0, "text").to_s.strip
    return default_advice("Empty response from Claude") if raw_text.empty?

    json_text = extract_json(raw_text)
    parsed    = JSON.parse(json_text)

    # Ensure every expected field is present; fill gaps rather than raising
    ADVICE_FIELDS.each_with_object(parsed) do |field, hash|
      hash[field] ||= default_value_for(field)
    end
  rescue JSON::ParserError => e
    Rails.logger.error("PortfolioAdvisorService — JSON parse failed: #{e.message}\nRaw: #{raw_text}")
    default_advice("Could not parse Claude's response as JSON")
  end

  # Strip markdown code fences if Claude wraps its output in them despite being asked not to.
  # This is a defensive measure against prompt non-compliance.
  def extract_json(text)
    if (match = text.match(/```(?:json)?\s*(\{.*\})\s*```/m))
      match[1]
    else
      # Trust that the text is raw JSON; let JSON.parse raise if it isn't
      text
    end
  end

  def default_value_for(field)
    case field
    when "alternative_allocations", "risk_factors" then []
    else "Unavailable — please review your portfolio manually."
    end
  end

  def default_advice(reason)
    Rails.logger.warn("PortfolioAdvisorService returning default advice: #{reason}")
    ADVICE_FIELDS.each_with_object({}) do |field, hash|
      hash[field] = default_value_for(field)
    end.merge(
      "summary"                => "Advice unavailable at this time. Please review your portfolio manually.",
      "rebalancing_rationale"  => @analysis[:rebalancing_threshold_breached] ?
                                    "Your portfolio has drifted beyond the #{@portfolio.rebalance_threshold}% threshold." :
                                    "Your portfolio is within acceptable drift limits.",
      "risk_factors"           => ["Automated advice unavailable — manual review recommended"]
    )
  end
end
