class Voucher < ApplicationRecord
  has_many :voucher_lines, dependent: :destroy
  scope :in_fiscal_year, ->(year) do
    y = year.to_i
    next all unless y.positive?

    where(recorded_on: Date.new(y, 1, 1)..Date.new(y, 12, 31))
  end

  accepts_nested_attributes_for :voucher_lines, allow_destroy: true, reject_if: :blank_line?

  before_validation :apply_defaults
  before_destroy :prevent_destroy_if_locked_account_included

  validates :recorded_on, presence: true
  validates :voucher_number, presence: true
  validate :at_least_one_line
  validate :balanced_entries
  validate :prevent_update_if_locked_account_included, on: :update

  validates :voucher_number, uniqueness: true

  def total_debit
    active_voucher_lines.sum { |line| line.debit_amount.to_d }
  end

  def total_credit
    active_voucher_lines.sum { |line| line.credit_amount.to_d }
  end

  def balance_difference
    total_debit - total_credit
  end

  def locked_account_codes
    return [] if id.blank?

    VoucherLine.joins(:account_master)
               .where(voucher_id: id, accounts: { is_lock: true })
               .distinct
               .pluck(:account_code)
  end

  def locked_for_edit?
    locked_account_codes.any?
  end

  private

  def apply_defaults
    self.recorded_on ||= Date.current
    self.voucher_number = default_number if voucher_number.blank?
  end

  def default_number
    date_str = (recorded_on || Date.current).strftime("%Y%m%d")
    last = Voucher.where("voucher_number LIKE ?", "#{date_str}-%").order(:voucher_number).last
    next_seq = last&.voucher_number.to_s.split("-").last.to_i + 1
    format("%<date>s-%<seq>03d", date: date_str, seq: [next_seq, 1].max)
  end

  def blank_line?(attrs)
    attrs.slice(:account_code, :account, :debit_amount, :credit_amount, :note).values.all?(&:blank?)
  end

  def active_voucher_lines
    voucher_lines.reject(&:marked_for_destruction?)
  end

  def at_least_one_line
    errors.add(:base, "明細を1行以上入力してください") if active_voucher_lines.empty?
  end

  def balanced_entries
    return if active_voucher_lines.empty?
    errors.add(:base, "借方と貸方の合計が一致していません") unless balance_difference.zero?
  end

  def prevent_update_if_locked_account_included
    return unless locked_for_edit?

    errors.add(:base, "ロックされた科目を含む仕訳は変更できません")
  end

  def prevent_destroy_if_locked_account_included
    return unless locked_for_edit?

    errors.add(:base, "ロックされた科目を含む仕訳は変更できません")
    throw(:abort)
  end
end
