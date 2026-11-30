class AddUserToContactInquiries < ActiveRecord::Migration[8.1]
  def change
    add_reference :contact_inquiries, :user, null: false, foreign_key: true
  end
end
