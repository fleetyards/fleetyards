# frozen_string_literal: true

module InventoryScoped
  # The ledger rolled up per stock position. Positions are addressed by a slug
  # derived from name, category and unit, so they survive being emptied out.
  module StockActions
    extend ActiveSupport::Concern
    include InventoryScoped

    def index
      authorize_stock!(:show?)

      @stock = inventory.persisted? ? inventory.current_stock(**stock_filters) : []
    end

    def show
      authorize_stock!(:show?)
    end

    def update
      authorize_stock!(:update?)

      change = inventory.update_stock_item(@stock_item, stock_item_params)

      unless change.valid?
        return render json: ValidationError.new("#{validation_error_scope}.update", errors: change.errors),
          status: :bad_request
      end

      @stock_item = inventory.stock_item(
        InventoryStockItem.slug_for(name: change.name, category: change.category, unit: change.unit)
      )

      render :show
    end

    def destroy
      authorize_stock!(:destroy?)

      inventory.destroy_stock_item(@stock_item)
    end

    def layout
      authorize_stock!(:update?)

      layout = ::Inventories::Layout.new(inventory:, placements: layout_params[:placements],
        position_ids: layout_params[:position_ids])

      unless layout.call
        return render json: ValidationError.new("#{validation_error_scope}.layout", errors: layout.errors),
          status: :bad_request
      end

      head :no_content
    end

    private def stock_filters
      {}
    end

    private def authorize_stock!(rule)
      authorize! inventory, with: inventory_policy, to: rule
    end

    private def stock_item_params
      params.permit(:name, :category, :unit).to_h.symbolize_keys
    end

    private def layout_params
      params.permit(position_ids: [], placements: %i[position_id hold x y z rotated size])
    end

    private def set_stock_item
      @stock_item = inventory.persisted? ? inventory.stock_item(params[:slug]) : nil

      not_found if @stock_item.blank?
    end
  end
end
