--!strict
-- TopupService: memproses pembelian Developer Product (Robux).
-- ProcessReceipt hanya boleh dipasang di satu skrip, yaitu di sini.

local MarketplaceService = game:GetService("MarketplaceService")

type ReceiptInfo = {
	PlayerId: number,
	ProductId: number,
	PurchaseId: string,
}

MarketplaceService.ProcessReceipt = function(receipt: ReceiptInfo): Enum.ProductPurchaseDecision
	-- TODO: beri hadiah, simpan PurchaseId ke profil, baru balas PurchaseGranted.
	-- Jangan balas PurchaseGranted sebelum hadiah tersimpan, karena Robux pemain sudah terpakai.
	warn(`[TopupService] Produk {receipt.ProductId} belum ditangani`)
	return Enum.ProductPurchaseDecision.NotProcessedYet
end
