class AddEnrollmentYearToUsers < ActiveRecord::Migration[8.1]
  def change
    add_column :users, :enrollment_year, :integer
  end
end
