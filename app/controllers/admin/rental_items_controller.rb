module Admin
  class RentalItemsController < BaseController
    before_action :set_rental_item, only: %i[edit update destroy]

    def index
      @rental_items = RentalItem.order(:kind, :name, :size)
    end

    def new
      @rental_item = RentalItem.new(kind: "helmet", quantity: 1)
    end

    def create
      @rental_item = RentalItem.new(rental_item_params)
      if @rental_item.save
        redirect_to admin_rental_items_path, notice: "#{@rental_item.label} added."
      else
        render :new, status: :unprocessable_entity
      end
    end

    def edit
    end

    def update
      if @rental_item.update(rental_item_params)
        redirect_to admin_rental_items_path, notice: "#{@rental_item.label} updated."
      else
        render :edit, status: :unprocessable_entity
      end
    end

    def destroy
      if @rental_item.destroy
        redirect_to admin_rental_items_path, notice: "Item removed.", status: :see_other
      else
        redirect_to admin_rental_items_path, alert: @rental_item.errors.full_messages.to_sentence,
                                             status: :see_other
      end
    end

    private
      def set_rental_item
        @rental_item = RentalItem.find(params[:id])
      end

      def rental_item_params
        params.expect(rental_item: %i[kind name size quantity])
      end
  end
end
