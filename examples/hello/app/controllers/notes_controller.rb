class NotesController < ApplicationController
  skip_forgery_protection only: :create

  def index
    @notes = Note.order(:id)
    respond_to do |format|
      format.html
      format.json { render json: @notes.pluck(:body) }
    end
  end

  def create
    Note.create!(body: params.require(:body))
    redirect_to notes_path, status: :see_other
  end
end
