require "test_helper"

class VoucherTest < ActiveSupport::TestCase
  setup do
    @cash = Account.find_or_create_by!(code: "101") do |account|
      account.name = "現金"
      account.category = "asset"
    end
    @sales = Account.find_or_create_by!(code: "401") do |account|
      account.name = "売上高"
      account.category = "revenue"
    end
  end

  test "excludes lines marked for destruction from balance validation" do
    voucher = Voucher.create!(
      recorded_on: Date.new(2026, 6, 1),
      description: "売上",
      voucher_lines_attributes: {
        "0" => { account_code: @cash.code, debit_amount: 1000, credit_amount: 0 },
        "1" => { account_code: @cash.code, debit_amount: 500, credit_amount: 0 },
        "2" => { account_code: @sales.code, debit_amount: 0, credit_amount: 1500 }
      }
    )

    extra_debit_line = voucher.voucher_lines.find_by!(debit_amount: 500)
    credit_line = voucher.voucher_lines.find_by!(credit_amount: 1500)

    updated = voucher.update(
      voucher_lines_attributes: {
        "0" => { id: extra_debit_line.id, _destroy: "1" },
        "1" => { id: credit_line.id, credit_amount: 1000 }
      }
    )

    assert updated, voucher.errors.full_messages.join(" / ")
    voucher.reload
    assert_equal 1000, voucher.total_debit.to_i
    assert_equal 1000, voucher.total_credit.to_i
    assert_equal 2, voucher.voucher_lines.count
  end
end
