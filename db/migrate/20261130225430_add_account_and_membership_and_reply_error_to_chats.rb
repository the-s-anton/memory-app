class AddAccountAndMembershipAndReplyErrorToChats < ActiveRecord::Migration[8.1]
  def change
    add_reference :chats, :account, null: false, foreign_key: true, type: :uuid
    add_reference :chats, :membership, null: false, foreign_key: true, type: :uuid
    add_column :chats, :reply_error, :text
  end
end
