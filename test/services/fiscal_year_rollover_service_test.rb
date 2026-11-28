require "test_helper"

class FiscalYearRolloverServiceTest < ActiveSupport::TestCase
  setup do
    @cash = create_account!("101", "現金", "asset")
    @equity = create_account!("301", "元入金", "equity")
    @sales = create_account!("401", "売上高", "revenue")

    Voucher.create!(
      recorded_on: Date.new(2025, 12, 31),
      description: "期末残高",
      voucher_lines_attributes: {
        "0" => { account_code: @cash.code, debit_amount: 1000, credit_amount: 0 },
        "1" => { account_code: @equity.code, debit_amount: 0, credit_amount: 1000 }
      }
    )

    Account.update_all(is_lock: true)
  end

  test "unlocks accounts after successful rollover" do
    voucher = FiscalYearRolloverService.new(from_year: 2025, to_year: 2026).execute!

    assert_equal Date.new(2026, 1, 1), voucher.recorded_on
    assert_equal false, @cash.reload.is_lock?
    assert_equal false, @equity.reload.is_lock?
    assert_equal false, @sales.reload.is_lock?
  end

  test "does not double count opening balances across consecutive rollovers" do
    FiscalYearRolloverService.new(from_year: 2025, to_year: 2026).execute!

    Voucher.create!(
      recorded_on: Date.new(2026, 6, 1),
      description: "現金売上",
      voucher_lines_attributes: {
        "0" => { account_code: @cash.code, debit_amount: 500, credit_amount: 0 },
        "1" => { account_code: @sales.code, debit_amount: 0, credit_amount: 500 }
      }
    )

    voucher = FiscalYearRolloverService.new(
      from_year: 2026,
      to_year: 2027,
      balancing_account_code: @equity.code
    ).execute!

    assert_equal Date.new(2027, 1, 1), voucher.recorded_on
    cash_line = voucher.voucher_lines.find_by!(account_code: @cash.code)
    assert_equal 1500, cash_line.debit_amount.to_i
  end

  test "includes prior year balances when previous rollover does not exist" do
    Account.update_all(is_lock: false)
    Voucher.create!(
      recorded_on: Date.new(2024, 12, 1),
      description: "前々年残高",
      voucher_lines_attributes: {
        "0" => { account_code: @cash.code, debit_amount: 2000, credit_amount: 0 },
        "1" => { account_code: @equity.code, debit_amount: 0, credit_amount: 2000 }
      }
    )

    voucher = FiscalYearRolloverService.new(from_year: 2025, to_year: 2026).execute!

    cash_line = voucher.voucher_lines.find_by!(account_code: @cash.code)
    assert_equal 3000, cash_line.debit_amount.to_i
  end

  test "does not double count when a rollover year is skipped" do
    Account.update_all(is_lock: false)
    Voucher.destroy_all
    Voucher.create!(
      recorded_on: Date.new(2023, 12, 31),
      description: "2023年残高",
      voucher_lines_attributes: {
        "0" => { account_code: @cash.code, debit_amount: 1000, credit_amount: 0 },
        "1" => { account_code: @equity.code, debit_amount: 0, credit_amount: 1000 }
      }
    )

    FiscalYearRolloverService.new(from_year: 2023, to_year: 2024).execute!
    voucher = FiscalYearRolloverService.new(from_year: 2025, to_year: 2026).execute!

    cash_line = voucher.voucher_lines.find_by!(account_code: @cash.code)
    assert_equal 1000, cash_line.debit_amount.to_i
  end

  private

  def create_account!(code, name, category)
    Account.find_or_create_by!(code: code) do |account|
      account.name = name
      account.category = category
    end
  end
end
